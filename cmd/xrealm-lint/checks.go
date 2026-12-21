package main

import (
	"encoding/json"
	"fmt"
	"go/ast"
	"go/parser"
	"go/token"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
)

func stripBOM(text string) (string, string) {
	text = strings.TrimPrefix(text, "\ufeff")
	if strings.Contains(text, "\ufeff") {
		return "", "BOM byte outside the first position"
	}
	return text, ""
}

func loadContracts(path string) (map[string]contract, string) {
	body, err := os.ReadFile(path)
	if err != nil {
		return map[string]contract{}, "manifest unreadable: " + err.Error()
	}
	text, bomErr := stripBOM(string(body))
	if bomErr != "" {
		return map[string]contract{}, "manifest unreadable: " + bomErr
	}
	var contracts []contract
	if err := json.Unmarshal([]byte(text), &contracts); err != nil {
		return map[string]contract{}, "manifest unreadable: " + err.Error()
	}
	if len(contracts) == 0 {
		return map[string]contract{}, "manifest unreadable: no entries"
	}
	index := map[string]contract{}
	for _, entry := range contracts {
		if entry.Module == "" {
			return map[string]contract{}, "manifest unreadable: empty module name"
		}
		if _, exists := index[entry.Module]; exists {
			return map[string]contract{}, "manifest unreadable: duplicate module entry " + entry.Module
		}
		index[entry.Module] = entry
	}
	return index, ""
}

func (rep *report) checkComments(file string, set *token.FileSet, parsed *ast.File) {
	for _, group := range parsed.Comments {
		rep.violations = append(rep.violations, file+":"+position(set, group.Pos())+": comment is forbidden")
	}
}

func (rep *report) checkFileLength(dir string, file string) {
	body, err := os.ReadFile(filepath.Join(dir, file))
	if err != nil {
		rep.violations = append(rep.violations, file+": read error: "+err.Error())
		return
	}
	lines := strings.Count(string(body), "\n") + 1
	if lines > maxFileLines {
		rep.violations = append(rep.violations, file+": file has "+fmt.Sprint(lines)+" lines, budget "+fmt.Sprint(maxFileLines))
	}
}

func (rep *report) checkFunctions(file string, parsed *ast.File, set *token.FileSet, crossing *[]string, reads *[]string, called map[string]bool) {
	for _, declaration := range parsed.Decls {
		function, ok := declaration.(*ast.FuncDecl)
		if !ok {
			continue
		}
		start := set.Position(function.Pos())
		end := set.Position(function.End())
		if end.Line-start.Line+1 > maxFuncLines {
			rep.violations = append(rep.violations, file+":"+fmt.Sprint(start.Line)+": function "+function.Name.Name+" exceeds "+fmt.Sprint(maxFuncLines)+" lines")
		}
		if isUnexportedGuard(function) {
			if _, exists := called[function.Name.Name]; !exists {
				called[function.Name.Name] = false
			}
		}
		if function.Body != nil {
			ast.Inspect(function.Body, func(node ast.Node) bool {
				call, ok := node.(*ast.CallExpr)
				if !ok {
					return true
				}
				if name := calleeName(call.Fun); isGuardName(name) {
					called[name] = true
				}
				return true
			})
		}
		if isCrossing(function) {
			if function.Recv != nil {
				rep.violations = append(rep.violations, file+":"+fmt.Sprint(start.Line)+": crossing function "+function.Name.Name+" must not have a receiver")
			}
			if function.Name.IsExported() {
				*crossing = append(*crossing, function.Name.Name)
			}
			names := function.Type.Params.List[0].Names
			if len(names) > 0 && names[0].Name != "cur" {
				rep.violations = append(rep.violations, file+":"+fmt.Sprint(start.Line)+": first realm parameter must be cur")
			}
			continue
		}
		if function.Name.IsExported() && isReadSurface(function) {
			*reads = append(*reads, function.Name.Name)
		}
	}
}

func (rep *report) checkManifest(modulePath string, dir string, files []string) {
	for _, file := range files {
		parsed, err := parser.ParseFile(token.NewFileSet(), filepath.Join(dir, file), nil, 0)
		if err != nil {
			continue
		}
		for _, declaration := range parsed.Decls {
			function, ok := declaration.(*ast.FuncDecl)
			if !ok || function.Recv != nil {
				continue
			}
			if function.Name.Name != "Manifest" || function.Type.Params.NumFields() != 0 {
				continue
			}
			if function.Type.Results == nil || function.Type.Results.NumFields() != 1 {
				rep.violations = append(rep.violations, modulePath+": Manifest must return exactly one value")
				return
			}
			if !returnsManifest(function.Type.Results.List[0].Type) {
				rep.violations = append(rep.violations, modulePath+": Manifest must return a Manifest type")
				return
			}
			return
		}
	}
	rep.violations = append(rep.violations, modulePath+": realm must export Manifest()")
}

func (rep *report) checkContract(modulePath string, crossing []string, reads []string, contracts map[string]contract) {
	entry, ok := contracts[modulePath]
	if !ok {
		if len(crossing) > 0 {
			rep.violations = append(rep.violations, modulePath+": no contract entry for crossing functions")
		}
		return
	}
	sort.Strings(crossing)
	expected := append([]string{}, entry.Crossing...)
	sort.Strings(expected)
	if strings.Join(crossing, ",") != strings.Join(expected, ",") {
		rep.violations = append(rep.violations, modulePath+": manifest drift: code "+strings.Join(crossing, ",")+" contract "+strings.Join(expected, ","))
	}
	if len(entry.Read) > 0 || len(reads) > 0 {
		sort.Strings(reads)
		expectedRead := append([]string{}, entry.Read...)
		sort.Strings(expectedRead)
		if strings.Join(reads, ",") != strings.Join(expectedRead, ",") {
			rep.violations = append(rep.violations, modulePath+": read surface drift: code "+strings.Join(reads, ",")+" contract "+strings.Join(expectedRead, ","))
		}
	}
}

func isGuardName(name string) bool {
	return strings.HasPrefix(name, "Require") || strings.HasPrefix(name, "require")
}

func isUnexportedGuard(function *ast.FuncDecl) bool {
	return strings.HasPrefix(function.Name.Name, "require")
}

func calleeName(expr ast.Expr) string {
	switch value := expr.(type) {
	case *ast.Ident:
		return value.Name
	case *ast.SelectorExpr:
		return value.Sel.Name
	case *ast.IndexExpr:
		return calleeName(value.X)
	default:
		return ""
	}
}

func (rep *report) checkPathLiterals(modulePath string, file string, parsed *ast.File) {
	ownSuffix, ownOK := namespaceSuffix(modulePath)
	if !ownOK {
		return
	}
	ast.Inspect(parsed, func(node ast.Node) bool {
		literal, ok := node.(*ast.BasicLit)
		if !ok || literal.Kind != token.STRING {
			return true
		}
		value, err := strconv.Unquote(literal.Value)
		if err != nil || value == modulePath {
			return true
		}
		suffix, pathOK := namespaceSuffix(value)
		if pathOK && suffix == ownSuffix {
			rep.violations = append(rep.violations, file+": path literal "+value+" shadows module "+modulePath+" under another namespace")
		}
		return true
	})
}

func namespaceSuffix(path string) (string, bool) {
	for _, prefix := range []string{"gno.land/r/", "gno.land/p/"} {
		if !strings.HasPrefix(path, prefix) {
			continue
		}
		rest := strings.TrimPrefix(path, prefix)
		slash := strings.Index(rest, "/")
		if slash < 0 {
			return "", false
		}
		return rest[slash:], true
	}
	return "", false
}

func (rep *report) checkGuards(modulePath string, called map[string]bool) {
	names := []string{}
	for name := range called {
		names = append(names, name)
	}
	sort.Strings(names)
	for _, name := range names {
		if !called[name] {
			rep.violations = append(rep.violations, modulePath+": guard "+name+" is declared but never called")
		}
	}
}

func position(set *token.FileSet, pos token.Pos) string {
	position := set.Position(pos)
	return fmt.Sprint(position.Line)
}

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
	"strings"
)

const (
	maxFileLines = 400
	maxFuncLines = 50
)

type contract struct {
	Module   string   `json:"module"`
	Crossing []string `json:"crossing"`
}

type report struct {
	violations []string
	packages   int
}

func main() {
	root := "."
	if len(os.Args) > 1 {
		root = os.Args[1]
	}
	rep := &report{}
	contracts := loadContracts(filepath.Join(root, "contracts.json"))
	walk(root, rep, contracts)
	if rep.packages == 0 {
		rep.violations = append(rep.violations, "no packages checked")
	}
	if len(rep.violations) == 0 {
		fmt.Println("xrealm-lint: ok")
		return
	}
	sort.Strings(rep.violations)
	for _, violation := range rep.violations {
		fmt.Println("xrealm-lint:", violation)
	}
	os.Exit(1)
}

func loadContracts(path string) map[string]contract {
	body, err := os.ReadFile(path)
	if err != nil {
		return map[string]contract{}
	}
	var contracts []contract
	if err := json.Unmarshal(body, &contracts); err != nil {
		return map[string]contract{}
	}
	index := map[string]contract{}
	for _, entry := range contracts {
		index[entry.Module] = entry
	}
	return index
}

func walk(root string, rep *report, contracts map[string]contract) {
	err := filepath.Walk(root, func(path string, info os.FileInfo, err error) error {
		if err != nil {
			return err
		}
		if !info.IsDir() {
			return nil
		}
		if strings.HasPrefix(info.Name(), ".") && path != root {
			return filepath.SkipDir
		}
		if info.Name() == "filetests" || info.Name() == "cmd" {
			return filepath.SkipDir
		}
		checkPackage(path, rep, contracts)
		return nil
	})
	if err != nil {
		rep.violations = append(rep.violations, "walk failed: "+err.Error())
	}
}

func checkPackage(dir string, rep *report, contracts map[string]contract) {
	modulePath, ok := readModule(filepath.Join(dir, "gnomod.toml"))
	if !ok {
		return
	}
	rep.packages = rep.packages + 1
	files := gnoFiles(dir)
	if len(files) == 0 {
		return
	}
	crossing := []string{}
	for _, file := range files {
		set := token.NewFileSet()
		parsed, err := parser.ParseFile(set, filepath.Join(dir, file), nil, parser.ParseComments)
		if err != nil {
			rep.violations = append(rep.violations, file+": parse error: "+err.Error())
			continue
		}
		rep.checkComments(file, set, parsed)
		rep.checkFileLength(dir, file)
		rep.checkFunctions(file, parsed, set, &crossing)
	}
	if strings.HasPrefix(modulePath, "gno.land/r/") {
		rep.checkManifest(modulePath, dir, files)
	}
	rep.checkContract(modulePath, crossing, contracts)
}

func gnoFiles(dir string) []string {
	entries, err := os.ReadDir(dir)
	if err != nil {
		return nil
	}
	files := []string{}
	for _, entry := range entries {
		name := entry.Name()
		if entry.IsDir() || !strings.HasSuffix(name, ".gno") {
			continue
		}
		if strings.HasSuffix(name, "_test.gno") || strings.HasSuffix(name, "_filetest.gno") {
			continue
		}
		files = append(files, name)
	}
	sort.Strings(files)
	return files
}

func readModule(path string) (string, bool) {
	body, err := os.ReadFile(path)
	if err != nil {
		return "", false
	}
	text := strings.TrimPrefix(string(body), "\ufeff")
	for _, line := range strings.Split(text, "\n") {
		line = strings.TrimSpace(line)
		if strings.HasPrefix(line, "module") {
			parts := strings.Split(line, "\"")
			if len(parts) >= 2 {
				return parts[1], true
			}
		}
	}
	return "", false
}

func (rep *report) checkComments(file string, set *token.FileSet, parsed *ast.File) {
	for _, group := range parsed.Comments {
		rep.violations = append(rep.violations, file+":"+position(set, group.Pos())+": comment is forbidden")
	}
}

func (rep *report) checkFileLength(dir string, file string) {
	body, err := os.ReadFile(filepath.Join(dir, file))
	if err != nil {
		return
	}
	lines := strings.Count(string(body), "\n") + 1
	if lines > maxFileLines {
		rep.violations = append(rep.violations, file+": file has "+fmt.Sprint(lines)+" lines, budget "+fmt.Sprint(maxFileLines))
	}
}

func (rep *report) checkFunctions(file string, parsed *ast.File, set *token.FileSet, crossing *[]string) {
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
		if isCrossing(function) {
			if function.Name.IsExported() {
				*crossing = append(*crossing, function.Name.Name)
			}
			if len(function.Type.Params.List[0].Names) > 0 && function.Type.Params.List[0].Names[0].Name != "cur" {
				rep.violations = append(rep.violations, file+":"+fmt.Sprint(start.Line)+": first realm parameter must be cur")
			}
		}
	}
}

func isCrossing(function *ast.FuncDecl) bool {
	if function.Type.Params == nil || len(function.Type.Params.List) == 0 {
		return false
	}
	first := function.Type.Params.List[0]
	if len(first.Names) == 0 {
		return false
	}
	ident, ok := first.Type.(*ast.Ident)
	return ok && ident.Name == "realm"
}

func (rep *report) checkManifest(modulePath string, dir string, files []string) {
	for _, file := range files {
		parsed, err := parser.ParseFile(token.NewFileSet(), filepath.Join(dir, file), nil, 0)
		if err != nil {
			continue
		}
		for _, declaration := range parsed.Decls {
			function, ok := declaration.(*ast.FuncDecl)
			if ok && function.Name.Name == "Manifest" && function.Type.Params.NumFields() == 0 {
				return
			}
		}
	}
	rep.violations = append(rep.violations, modulePath+": realm must export Manifest()")
}

func (rep *report) checkContract(modulePath string, crossing []string, contracts map[string]contract) {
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
}

func position(set *token.FileSet, pos token.Pos) string {
	position := set.Position(pos)
	return fmt.Sprint(position.Line)
}

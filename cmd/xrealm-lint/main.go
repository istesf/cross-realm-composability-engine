package main

import (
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
	Read     []string `json:"read"`
}

type report struct {
	violations []string
	packages   int
	seen       map[string]bool
}

func main() {
	root := "."
	cli := false
	if len(os.Args) > 1 {
		root = os.Args[1]
		cli = true
	}
	rep := &report{seen: map[string]bool{}}
	contracts, err := loadContracts(filepath.Join(root, "contracts.json"))
	if err != "" {
		rep.violations = append(rep.violations, "contracts.json: "+err)
	}
	walk(root, rep, contracts)
	if cli && rep.packages < len(contracts) {
		rep.violations = append(rep.violations, "coverage: checked "+fmt.Sprint(rep.packages)+" packages, expected at least "+fmt.Sprint(len(contracts)))
	}
	if rep.packages == 0 {
		rep.violations = append(rep.violations, "no packages checked")
	}
	for module := range contracts {
		if !rep.seen[module] {
			rep.violations = append(rep.violations, module+": manifest entry has no package in the tree")
		}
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

func walk(root string, rep *report, contracts map[string]contract) {
	err := filepath.Walk(root, func(path string, info os.FileInfo, err error) error {
		if err != nil {
			rep.violations = append(rep.violations, path+": walk error: "+err.Error())
			return nil
		}
		if info.Mode()&os.ModeSymlink != 0 {
			rep.violations = append(rep.violations, path+": symlink is not allowed")
			return nil
		}
		if !info.IsDir() {
			return nil
		}
		if path == root {
			modulePath, hasModule, moduleErr := readModule(filepath.Join(path, "gnomod.toml"))
			if moduleErr != "" {
				rep.violations = append(rep.violations, path+": gnomod.toml unreadable: "+moduleErr)
			} else if hasModule {
				checkPackage(modulePath, path, rep, contracts)
			}
			return nil
		}
		return visitDirectory(path, info, rep, contracts)
	})
	if err != nil {
		rep.violations = append(rep.violations, "walk failed: "+err.Error())
	}
}

func visitDirectory(path string, info os.FileInfo, rep *report, contracts map[string]contract) error {
	if strings.HasPrefix(info.Name(), ".") {
		if _, hasModule, _ := readModule(filepath.Join(path, "gnomod.toml")); hasModule {
			rep.violations = append(rep.violations, path+": package under a hidden directory")
		}
		return filepath.SkipDir
	}
	modulePath, hasModule, moduleErr := readModule(filepath.Join(path, "gnomod.toml"))
	if moduleErr != "" {
		rep.violations = append(rep.violations, path+": gnomod.toml unreadable: "+moduleErr)
		return filepath.SkipDir
	}
	if hasModule {
		if info.Name() == "filetests" || info.Name() == "cmd" {
			rep.violations = append(rep.violations, path+": package in a reserved directory")
		}
		checkPackage(modulePath, path, rep, contracts)
		return nil
	}
	if info.Name() == "filetests" || info.Name() == "cmd" {
		return filepath.SkipDir
	}
	if hasGnoFiles(path) {
		rep.violations = append(rep.violations, path+": gnomod.toml missing")
	}
	return nil
}

func checkPackage(modulePath string, dir string, rep *report, contracts map[string]contract) {
	rep.packages = rep.packages + 1
	rep.seen[modulePath] = true
	entries, err := os.ReadDir(dir)
	if err != nil {
		rep.violations = append(rep.violations, dir+": read error: "+err.Error())
		return
	}
	files := gnoFiles(entries)
	checkFiletestOnly(modulePath, dir, files, entries, rep, contracts)
	if len(files) == 0 {
		return
	}
	crossing := []string{}
	reads := []string{}
	called := map[string]bool{}
	for _, file := range files {
		set := token.NewFileSet()
		parsed, err := parser.ParseFile(set, filepath.Join(dir, file), nil, parser.ParseComments)
		if err != nil {
			rep.violations = append(rep.violations, file+": parse error: "+err.Error())
			continue
		}
		rep.checkComments(file, set, parsed)
		rep.checkFileLength(dir, file)
		rep.checkPathLiterals(modulePath, file, parsed)
		rep.checkFunctions(file, parsed, set, &crossing, &reads, called)
	}
	rep.checkGuards(modulePath, called)
	if strings.HasPrefix(modulePath, "gno.land/r/") {
		rep.checkManifest(modulePath, dir, files)
	}
	rep.checkContract(modulePath, crossing, reads, contracts)
}

func checkFiletestOnly(modulePath string, dir string, files []string, entries []os.DirEntry, rep *report, contracts map[string]contract) {
	if !strings.HasPrefix(modulePath, "gno.land/r/") || len(files) > 0 {
		return
	}
	if len(filetestFiles(entries)) == 0 {
		rep.violations = append(rep.violations, dir+": empty package without code or filetests")
		return
	}
	if _, ok := contracts[modulePath]; ok {
		rep.violations = append(rep.violations, modulePath+": filetest-only package must not declare a contract")
	}
}

func gnoFiles(entries []os.DirEntry) []string {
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

func filetestFiles(entries []os.DirEntry) []string {
	files := []string{}
	for _, entry := range entries {
		if !entry.IsDir() && strings.HasSuffix(entry.Name(), "_filetest.gno") {
			files = append(files, entry.Name())
		}
	}
	return files
}

func hasGnoFiles(dir string) bool {
	entries, err := os.ReadDir(dir)
	if err != nil {
		return false
	}
	return len(gnoFiles(entries)) > 0
}

func readModule(path string) (string, bool, string) {
	body, err := os.ReadFile(path)
	if err != nil {
		return "", false, ""
	}
	text, bomErr := stripBOM(string(body))
	if bomErr != "" {
		return "", false, bomErr
	}
	found := ""
	for _, line := range strings.Split(text, "\n") {
		line = strings.TrimSpace(line)
		if !strings.HasPrefix(line, "module") {
			continue
		}
		rest := strings.TrimSpace(strings.TrimPrefix(line, "module"))
		if !strings.HasPrefix(rest, "=") && !strings.HasPrefix(rest, "\"") && !strings.HasPrefix(rest, "'") {
			continue
		}
		value, ok := parseModuleValue(rest)
		if !ok {
			return "", false, "malformed module declaration"
		}
		if found != "" {
			return "", false, "duplicate module declaration"
		}
		found = value
	}
	if found == "" {
		return "", false, ""
	}
	return found, true, ""
}

func parseModuleValue(rest string) (string, bool) {
	rest = strings.TrimSpace(strings.TrimPrefix(rest, "="))
	rest = strings.TrimSpace(rest)
	for _, quote := range []string{"\"", "'"} {
		if strings.HasPrefix(rest, quote) {
			parts := strings.Split(rest, quote)
			if len(parts) >= 3 && strings.TrimSpace(parts[len(parts)-1]) == "" {
				return parts[1], true
			}
			return "", false
		}
	}
	return "", false
}

func isReadSurface(function *ast.FuncDecl) bool {
	name := function.Name.Name
	if name == "Manifest" || name == "Render" {
		return false
	}
	if function.Type.Params != nil && function.Type.Params.NumFields() > 0 {
		return false
	}
	if function.Type.Results == nil || function.Type.Results.NumFields() == 0 {
		return false
	}
	return true
}

func isCrossing(function *ast.FuncDecl) bool {
	if function.Type.Params == nil || len(function.Type.Params.List) == 0 {
		return false
	}
	first := function.Type.Params.List[0]
	if ident, ok := first.Type.(*ast.Ident); ok && ident.Name == "realm" {
		return true
	}
	if sel, ok := first.Type.(*ast.SelectorExpr); ok && sel.Sel.Name == "realm" {
		return true
	}
	return false
}

func returnsManifest(expr ast.Expr) bool {
	switch value := expr.(type) {
	case *ast.Ident:
		return value.Name == "Manifest"
	case *ast.SelectorExpr:
		return value.Sel.Name == "Manifest"
	default:
		return false
	}
}

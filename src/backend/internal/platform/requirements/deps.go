package requirements

import (
	_ "embed"
	"fmt"
	"slices"
	"strings"
)

// ============================
// Config
// ============================

// depsTable is the single list of libraries, Qt parts, QML modules, commands and build tools.
// The launcher script and the xmake build read the same file.
//
//go:embed deps.tsv
var depsTable string

const (
	depsColumns = 9

	kindLib      = "lib"
	kindQtPlugin = "qtplugin"
	kindQML      = "qml"

	familyArch     = "arch"
	familyDebian   = "debian"
	familyFedora   = "fedora"
	familyOpenSUSE = "opensuse"

	missingPrefix = "Missing: "
	installPrefix = "Install: "
)

// familyLabels lists the families in the order the unknown-distro lines use.
var familyLabels = []struct {
	family string
	label  string
}{
	{familyArch, "Arch:"},
	{familyDebian, "Debian/Ubuntu:"},
	{familyFedora, "Fedora:"},
	{familyOpenSUSE, "openSUSE:"},
}

var archIDs = []string{"arch", "cachyos", "manjaro", "endeavouros"}
var debianIDs = []string{"debian", "ubuntu"}
var fedoraIDs = []string{"fedora", "rhel"}

// ============================
// Types
// ============================

// Dep is one row of deps.tsv. Packages maps a distro family to its package name.
type Dep struct {
	ID        string
	Kind      string
	Probe     string
	NeededFor string
	Required  bool
	Packages  map[string]string
}

// ============================
// Helpers
// ============================

var allDeps = mustParseDeps(depsTable)

func mustParseDeps(table string) []Dep {
	deps, err := ParseDeps(table)
	if err != nil {
		panic("requirements: deps.tsv: " + err.Error())
	}
	return deps
}

// ParseDeps reads the tab-separated table. The first line is the header.
func ParseDeps(table string) ([]Dep, error) {
	lines := strings.Split(strings.TrimSpace(table), "\n")
	var deps []Dep
	for index, line := range lines[1:] {
		dep, err := parseDepLine(line)
		if err != nil {
			return nil, fmt.Errorf("row %d: %w", index+2, err)
		}
		deps = append(deps, dep)
	}
	return deps, nil
}

func parseDepLine(line string) (Dep, error) {
	fields := strings.Split(line, "\t")
	if len(fields) != depsColumns {
		return Dep{}, fmt.Errorf("want %d columns, got %d", depsColumns, len(fields))
	}
	required, err := parseRequired(fields[4])
	if err != nil {
		return Dep{}, err
	}
	return Dep{
		ID:        fields[0],
		Kind:      fields[1],
		Probe:     fields[2],
		NeededFor: fields[3],
		Required:  required,
		Packages: map[string]string{
			familyArch:     fields[5],
			familyDebian:   fields[6],
			familyFedora:   fields[7],
			familyOpenSUSE: fields[8],
		},
	}, nil
}

func parseRequired(value string) (bool, error) {
	switch value {
	case "yes":
		return true, nil
	case "no":
		return false, nil
	}
	return false, fmt.Errorf("required must be yes or no, got %q", value)
}

// depByID returns the row with this id. The ids are fixed in code, so a miss is a programming error.
func depByID(id string) Dep {
	for _, dep := range allDeps {
		if dep.ID == id {
			return dep
		}
	}
	panic("requirements: no deps.tsv row with id " + id)
}

func depsOfKind(kind string) []Dep {
	var deps []Dep
	for _, dep := range allDeps {
		if dep.Kind == kind {
			deps = append(deps, dep)
		}
	}
	return deps
}

// DetectFamily reads ID and then ID_LIKE from os-release text and returns the distro family, or "" when unknown.
func DetectFamily(osRelease string) string {
	values := parseOSRelease(osRelease)
	candidates := append([]string{values["ID"]}, strings.Fields(values["ID_LIKE"])...)
	for _, word := range candidates {
		if family := familyOfWord(word); family != "" {
			return family
		}
	}
	return ""
}

func parseOSRelease(text string) map[string]string {
	values := map[string]string{}
	for _, line := range strings.Split(text, "\n") {
		key, value, found := strings.Cut(strings.TrimSpace(line), "=")
		if found {
			values[key] = strings.Trim(value, `"'`)
		}
	}
	return values
}

func familyOfWord(word string) string {
	switch {
	case slices.Contains(archIDs, word):
		return familyArch
	case slices.Contains(debianIDs, word):
		return familyDebian
	case slices.Contains(fedoraIDs, word):
		return familyFedora
	case word == "suse" || strings.HasPrefix(word, "opensuse"):
		return familyOpenSUSE
	}
	return ""
}

// missingLine is the first line of a missing item: what it is needed for, and the probe that failed.
func missingLine(dep Dep) string {
	return fmt.Sprintf("%s%s (%s)", missingPrefix, dep.NeededFor, dep.Probe)
}

// installLines gives the package line for the family, or one labelled line per family when the family is unknown.
func installLines(dep Dep, family string) []string {
	if family != "" {
		return []string{installPrefix + dep.Packages[family]}
	}
	var lines []string
	for _, known := range familyLabels {
		lines = append(lines, known.label+" "+dep.Packages[known.family])
	}
	return lines
}

// missingProblem builds the problem for one missing row: the Missing line as Message, the Install lines as Hint.
func missingProblem(kind string, dep Dep, family string) Problem {
	return Problem{
		Kind:    kind,
		Message: missingLine(dep),
		Hint:    strings.Join(installLines(dep, family), "\n"),
	}
}

// installHint is the Install text alone, for problems that are not a missing row.
func installHint(dep Dep, family string) string {
	return strings.Join(installLines(dep, family), "\n")
}

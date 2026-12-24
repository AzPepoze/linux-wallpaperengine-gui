package requirements

import (
	"reflect"
	"strings"
	"testing"
)

// ============================
// Main logic tests
// ============================

func TestDepsTableParses(t *testing.T) {
	deps, err := ParseDeps(depsTable)
	if err != nil {
		t.Fatalf("ParseDeps error = %v", err)
	}
	if len(deps) == 0 {
		t.Fatal("deps.tsv has no rows")
	}
	seen := map[string]bool{}
	for _, dep := range deps {
		if seen[dep.ID] {
			t.Errorf("duplicate id %q", dep.ID)
		}
		seen[dep.ID] = true
		if len(dep.Packages) != len(familyLabels) {
			t.Errorf("row %q has %d package columns, want %d", dep.ID, len(dep.Packages), len(familyLabels))
		}
	}
}

func TestParseDepsRejectsBadRows(t *testing.T) {
	tests := []struct {
		name  string
		table string
	}{
		{"short row", "id\tkind\tprobe\tneeded\trequired\tarch\tdebian\tfedora\topensuse\nqt\tlib\tx\ty\tyes\ta\tb\tc"},
		{"required not yes or no", "id\tkind\tprobe\tneeded\trequired\tarch\tdebian\tfedora\topensuse\nqt\tlib\tx\ty\tmaybe\ta\tb\tc\td"},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if _, err := ParseDeps(test.table); err == nil {
				t.Fatal("ParseDeps error = nil, want an error")
			}
		})
	}
}

func TestDetectFamily(t *testing.T) {
	tests := []struct {
		name      string
		osRelease string
		want      string
	}{
		{"arch", "ID=arch\n", familyArch},
		{"cachyos via ID_LIKE", "ID=cachyos\nID_LIKE=arch\n", familyArch},
		{"ubuntu", "ID=ubuntu\nID_LIKE=debian\n", familyDebian},
		{"linuxmint via ID_LIKE", "ID=linuxmint\nID_LIKE=\"ubuntu debian\"\n", familyDebian},
		{"fedora", "ID=fedora\n", familyFedora},
		{"rhel-like via ID_LIKE", "ID=rocky\nID_LIKE=\"rhel centos fedora\"\n", familyFedora},
		{"opensuse tumbleweed", "ID=opensuse-tumbleweed\nID_LIKE=\"suse opensuse\"\n", familyOpenSUSE},
		{"unknown", "ID=gentoo\nID_LIKE=\"\"\n", ""},
		{"empty", "", ""},
	}
	for _, test := range tests {
		t.Run(test.name, func(t *testing.T) {
			if got := DetectFamily(test.osRelease); got != test.want {
				t.Errorf("DetectFamily() = %q, want %q", got, test.want)
			}
		})
	}
}

func TestMissingProblemPerFamily(t *testing.T) {
	core := depByID(qtCoreID)
	tests := []struct {
		family string
		want   string
	}{
		{familyArch, "Install: qt6-base"},
		{familyDebian, "Install: libqt6core6t64"},
		{familyFedora, "Install: qt6-qtbase"},
		{familyOpenSUSE, "Install: libQt6Core6"},
	}
	for _, test := range tests {
		t.Run(test.family, func(t *testing.T) {
			problem := missingProblem(KindQt, core, test.family)
			if problem.Message != "Missing: Qt 6 Core library (libQt6Core.so.6)" {
				t.Errorf("Message = %q", problem.Message)
			}
			if problem.Hint != test.want {
				t.Errorf("Hint = %q, want %q", problem.Hint, test.want)
			}
		})
	}
}

func TestMissingProblemUnknownFamilyListsAllFour(t *testing.T) {
	problem := missingProblem(KindQt, depByID(qtCoreID), "")
	want := []string{
		"Arch: qt6-base",
		"Debian/Ubuntu: libqt6core6t64",
		"Fedora: qt6-qtbase",
		"openSUSE: libQt6Core6",
	}
	if got := strings.Split(problem.Hint, "\n"); !reflect.DeepEqual(got, want) {
		t.Errorf("Hint lines = %q, want %q", got, want)
	}
}

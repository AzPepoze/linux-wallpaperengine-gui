package dialog

import (
	"errors"
	"strings"
	"testing"

	"linux-wallpaperengine-gui/src/backend/internal/platform/requirements"
)

// ============================
// Helpers
// ============================

type fakeRun struct {
	name string
	args []string
}

type fakeNotification struct {
	level   string
	title   string
	message string
}

type fakeRunner struct {
	available     map[string]bool
	output        string
	exitCode      int
	runs          []fakeRun
	notifications []fakeNotification
}

func (runner *fakeRunner) deps() Deps {
	return Deps{
		LookPath: func(name string) (string, error) {
			if runner.available[name] {
				return "/usr/bin/" + name, nil
			}
			return "", errors.New("not found")
		},
		Run: func(name string, args ...string) ([]byte, int, error) {
			runner.runs = append(runner.runs, fakeRun{name: name, args: append([]string{}, args...)})
			return []byte(runner.output), runner.exitCode, nil
		},
		Notify: func(level, title, message string) {
			runner.notifications = append(runner.notifications, fakeNotification{level: level, title: title, message: message})
		},
	}
}

func hasArg(args []string, want string) bool {
	for _, arg := range args {
		if arg == want {
			return true
		}
	}
	return false
}

// ============================
// Main logic tests
// ============================

func TestShowDialogPicksZenity(t *testing.T) {
	runner := &fakeRunner{
		available: map[string]bool{zenityBinary: true, kdialogBinary: true},
		output:    "Open Settings\n",
	}

	chosen, err := New(runner.deps()).ShowDialog(KindWarning, "Problems found", "one problem", []string{"Open Settings", "OK"})
	if err != nil {
		t.Fatalf("ShowDialog error = %v", err)
	}
	if chosen != "Open Settings" {
		t.Errorf("chosen = %q, want %q", chosen, "Open Settings")
	}
	if len(runner.runs) != 1 {
		t.Fatalf("runs = %d, want 1", len(runner.runs))
	}
	if runner.runs[0].name != zenityBinary {
		t.Errorf("binary = %q, want %q", runner.runs[0].name, zenityBinary)
	}
	for _, want := range []string{"--warning", "--title=Problems found", "--text=one problem", "--extra-button=Open Settings", "--ok-label=OK"} {
		if !hasArg(runner.runs[0].args, want) {
			t.Errorf("args %q missing %q", runner.runs[0].args, want)
		}
	}
	if len(runner.notifications) != 0 {
		t.Errorf("notifications = %d, want 0", len(runner.notifications))
	}
}

func TestShowDialogZenityOKButton(t *testing.T) {
	runner := &fakeRunner{available: map[string]bool{zenityBinary: true}}

	chosen, err := New(runner.deps()).ShowDialog(KindError, "Problems found", "one problem", []string{"Open Settings", "OK"})
	if err != nil {
		t.Fatalf("ShowDialog error = %v", err)
	}
	if chosen != "OK" {
		t.Errorf("chosen = %q, want %q", chosen, "OK")
	}
	if !hasArg(runner.runs[0].args, "--error") {
		t.Errorf("args %q missing %q", runner.runs[0].args, "--error")
	}
}

func TestShowDialogPicksKdialog(t *testing.T) {
	runner := &fakeRunner{available: map[string]bool{kdialogBinary: true}}

	chosen, err := New(runner.deps()).ShowDialog(KindWarning, "Problems found", "one problem", []string{"Open Settings", "OK"})
	if err != nil {
		t.Fatalf("ShowDialog error = %v", err)
	}
	if chosen != "Open Settings" {
		t.Errorf("chosen = %q, want %q", chosen, "Open Settings")
	}
	if len(runner.runs) != 1 || runner.runs[0].name != kdialogBinary {
		t.Fatalf("runs = %+v, want one kdialog run", runner.runs)
	}
	for _, want := range []string{"--warningyesno", "one problem", "Problems found", "Open Settings", "OK"} {
		if !hasArg(runner.runs[0].args, want) {
			t.Errorf("args %q missing %q", runner.runs[0].args, want)
		}
	}

	runner.exitCode = 1
	chosen, err = New(runner.deps()).ShowDialog(KindWarning, "Problems found", "one problem", []string{"Open Settings", "OK"})
	if err != nil {
		t.Fatalf("ShowDialog error = %v", err)
	}
	if chosen != "OK" {
		t.Errorf("chosen = %q, want %q", chosen, "OK")
	}
}

func TestShowDialogFallsBackToNotification(t *testing.T) {
	runner := &fakeRunner{available: map[string]bool{}}

	chosen, err := New(runner.deps()).ShowDialog(KindWarning, "Problems found", "one problem", []string{"Open Settings", "OK"})
	if err != nil {
		t.Fatalf("ShowDialog error = %v", err)
	}
	if chosen != "OK" {
		t.Errorf("chosen = %q, want %q", chosen, "OK")
	}
	if len(runner.runs) != 0 {
		t.Errorf("runs = %d, want 0", len(runner.runs))
	}
	if len(runner.notifications) != 1 {
		t.Fatalf("notifications = %d, want 1", len(runner.notifications))
	}
	note := runner.notifications[0]
	if note.level != "warn" || note.title != "Problems found" || note.message != "one problem" {
		t.Errorf("notification = %+v, want warn/Problems found/one problem", note)
	}
}

func TestShowProblemsCalledOnceForThreeProblems(t *testing.T) {
	runner := &fakeRunner{
		available: map[string]bool{zenityBinary: true},
		output:    "OK",
	}
	problems := []requirements.Problem{
		{Kind: requirements.KindEngine, Message: "linux-wallpaperengine not found (looked in: PATH)"},
		{Kind: requirements.KindWorkshop, Message: "Workshop directory not set and not detected"},
		{Kind: requirements.KindWallpaperEngine, Message: "Wallpaper Engine directory not set and not detected"},
	}

	chosen, err := New(runner.deps()).ShowProblems(problems, "Problems found", "OK")
	if err != nil {
		t.Fatalf("ShowProblems error = %v", err)
	}
	if chosen != "OK" {
		t.Errorf("chosen = %q, want %q", chosen, "OK")
	}
	if len(runner.runs) != 1 {
		t.Fatalf("runs = %d, want 1", len(runner.runs))
	}
	for _, arg := range runner.runs[0].args {
		if strings.HasPrefix(arg, "--extra-button=") {
			t.Errorf("args %q has an extra button, want only OK", runner.runs[0].args)
		}
	}
	textArg := ""
	for _, arg := range runner.runs[0].args {
		if strings.HasPrefix(arg, "--text=") {
			textArg = strings.TrimPrefix(arg, "--text=")
		}
	}
	for _, problem := range problems {
		if !strings.Contains(textArg, "- "+problem.Message) {
			t.Errorf("text %q missing bullet %q", textArg, problem.Message)
		}
	}
}

func TestShowProblemsNoProblemsNoDialog(t *testing.T) {
	runner := &fakeRunner{available: map[string]bool{zenityBinary: true}}

	chosen, err := New(runner.deps()).ShowProblems(nil, "Problems found", "OK")
	if err != nil {
		t.Fatalf("ShowProblems error = %v", err)
	}
	if chosen != "" {
		t.Errorf("chosen = %q, want %q", chosen, "")
	}
	if len(runner.runs) != 0 || len(runner.notifications) != 0 {
		t.Errorf("runs = %d, notifications = %d, want 0 and 0", len(runner.runs), len(runner.notifications))
	}
}

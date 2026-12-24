package dialog

import (
	"errors"
	"os/exec"
	"strings"

	"linux-wallpaperengine-gui/src/backend/internal/platform/notification"
	"linux-wallpaperengine-gui/src/backend/internal/platform/requirements"
)

// ============================
// Config
// ============================

const (
	KindWarning = "warning"
	KindError   = "error"
	KindInfo    = "info"

	zenityBinary  = "zenity"
	kdialogBinary = "kdialog"
)

// dialogBinaries is the ordered list of dialog tools tried, first match wins.
var dialogBinaries = []string{zenityBinary, kdialogBinary}

// ============================
// Types
// ============================

// Deps holds every outside effect the dialogs use, so tests can replace them.
type Deps struct {
	LookPath func(name string) (string, error)
	Run      func(name string, args ...string) (output []byte, exitCode int, err error)
	Notify   func(level, title, message string)
}

// DefaultDeps runs the real dialog tools and, as a last resort, a desktop notification.
func DefaultDeps() Deps {
	return Deps{
		LookPath: exec.LookPath,
		Run:      runCommand,
		Notify:   notification.Notify,
	}
}

type Dialog struct {
	deps Deps
}

func New(deps Deps) *Dialog {
	return &Dialog{deps: deps}
}

// ============================
// Helpers
// ============================

func runCommand(name string, args ...string) ([]byte, int, error) {
	command := exec.Command(name, args...)
	output, err := command.Output()
	exitCode := 0
	if command.ProcessState != nil {
		exitCode = command.ProcessState.ExitCode()
	}
	if err != nil {
		var exitErr *exec.ExitError
		if errors.As(err, &exitErr) {
			return output, exitCode, nil
		}
		return output, exitCode, err
	}
	return output, exitCode, nil
}

func primaryButton(buttons []string) string {
	if len(buttons) == 0 {
		return ""
	}
	return buttons[len(buttons)-1]
}

func zenityFlag(kind string) string {
	switch kind {
	case KindWarning:
		return "--warning"
	case KindError:
		return "--error"
	default:
		return "--info"
	}
}

func kdialogFlag(kind string) string {
	switch kind {
	case KindWarning:
		return "--sorry"
	case KindError:
		return "--error"
	default:
		return "--msgbox"
	}
}

func notificationLevel(kind string) string {
	switch kind {
	case KindWarning:
		return "warn"
	case KindError:
		return "error"
	default:
		return "info"
	}
}

// ============================
// Main logic
// ============================

// ShowDialog shows one native dialog with zenity or kdialog, falling back to a
// desktop notification when neither is on PATH. The last button is the primary
// (OK) button; earlier buttons are extras. It returns the label the user picked,
// or "" when the dialog was dismissed without choosing.
func ShowDialog(kind, title, message string, buttons []string) (string, error) {
	return New(DefaultDeps()).ShowDialog(kind, title, message, buttons)
}

func (dialog *Dialog) ShowDialog(kind, title, message string, buttons []string) (string, error) {
	for _, binary := range dialogBinaries {
		if _, err := dialog.deps.LookPath(binary); err != nil {
			continue
		}
		switch binary {
		case zenityBinary:
			return dialog.showZenity(kind, title, message, buttons)
		case kdialogBinary:
			return dialog.showKdialog(kind, title, message, buttons)
		}
	}
	dialog.deps.Notify(notificationLevel(kind), title, message)
	return primaryButton(buttons), nil
}

// ShowProblems shows the startup problems as one dialog, or nothing when there
// are none. The Open Settings button is returned when the user picks it.
func ShowProblems(problems []requirements.Problem, title, openSettingsLabel, okLabel string) (string, error) {
	return New(DefaultDeps()).ShowProblems(problems, title, openSettingsLabel, okLabel)
}

func (dialog *Dialog) ShowProblems(problems []requirements.Problem, title, openSettingsLabel, okLabel string) (string, error) {
	if len(problems) == 0 {
		return "", nil
	}
	return dialog.ShowDialog(KindWarning, title, requirements.Summary(problems), []string{openSettingsLabel, okLabel})
}

func (dialog *Dialog) showZenity(kind, title, message string, buttons []string) (string, error) {
	primary := primaryButton(buttons)
	args := []string{zenityFlag(kind), "--title=" + title, "--text=" + message}
	if primary != "" {
		args = append(args, "--ok-label="+primary)
	}
	for index := 0; index < len(buttons)-1; index++ {
		args = append(args, "--extra-button="+buttons[index])
	}
	output, exitCode, err := dialog.deps.Run(zenityBinary, args...)
	if err != nil {
		return "", err
	}
	if exitCode != 0 {
		return "", nil
	}
	if chosen := strings.TrimSpace(string(output)); chosen != "" {
		return chosen, nil
	}
	return primary, nil
}

func (dialog *Dialog) showKdialog(kind, title, message string, buttons []string) (string, error) {
	primary := primaryButton(buttons)
	if len(buttons) >= 2 {
		flag := "--yesno"
		if kind == KindWarning {
			flag = "--warningyesno"
		}
		args := []string{flag, message, "--title", title, "--yes-label", buttons[0], "--no-label", primary}
		_, exitCode, err := dialog.deps.Run(kdialogBinary, args...)
		if err != nil {
			return "", err
		}
		switch exitCode {
		case 0:
			return buttons[0], nil
		case 1:
			return primary, nil
		default:
			return "", nil
		}
	}
	args := []string{kdialogFlag(kind), message, "--title", title}
	if primary != "" {
		args = append(args, "--ok-label", primary)
	}
	_, exitCode, err := dialog.deps.Run(kdialogBinary, args...)
	if err != nil {
		return "", err
	}
	if exitCode != 0 {
		return "", nil
	}
	return primary, nil
}

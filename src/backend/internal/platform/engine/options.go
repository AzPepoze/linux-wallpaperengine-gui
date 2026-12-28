package engine

import "strings"

// Option is one engine option as `--help-json` describes it.
type Option struct {
	Names       []string `json:"names"`
	Kind        string   `json:"kind"`
	Value       string   `json:"value,omitempty"`
	Default     string   `json:"default"`
	Choices     []string `json:"choices,omitempty"`
	Description string   `json:"description"`
	Setting     bool     `json:"setting"`
	Live        bool     `json:"live"`
}

type OptionGroup struct {
	ID      string   `json:"id"`
	Title   string   `json:"title"`
	Options []Option `json:"options"`
}

type OptionList struct {
	Schema  int           `json:"schema"`
	Version string        `json:"version"`
	Groups  []OptionGroup `json:"groups"`
}

// LongName is the name an option is stored under: its first `--` spelling.
func (option Option) LongName() string {
	for _, name := range option.Names {
		if strings.HasPrefix(name, "--") {
			return name
		}
	}
	return ""
}

// Find returns the option that has this spelling.
func (list OptionList) Find(name string) (Option, bool) {
	for _, group := range list.Groups {
		for _, option := range group.Options {
			for _, spelling := range option.Names {
				if spelling == name {
					return option, true
				}
			}
		}
	}
	return Option{}, false
}

// Options returns the options of this engine.
func Options(execPath string) OptionList {
	return OptionList{}
}

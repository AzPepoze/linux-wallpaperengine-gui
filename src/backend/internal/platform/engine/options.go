package engine

import (
	_ "embed"
	"encoding/json"
	"strings"
	"sync"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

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

// SettingsGroup is one section of the settings page: its heading ("" for none) and its option long names in display order.
type SettingsGroup struct {
	Section string   `json:"section"`
	Heading string   `json:"heading"`
	Options []string `json:"options"`
}

type OptionList struct {
	Schema   int             `json:"schema"`
	Version  string          `json:"version"`
	Groups   []OptionGroup   `json:"groups"`
	Settings []SettingsGroup `json:"settings,omitempty"`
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

//go:embed builtin-options.json
var builtinOptionsJSON []byte

var builtinOptions = mustParseOptionList(builtinOptionsJSON)

// optionsTimeout bounds --help-json, which looks for GPUs: a sleeping one takes longer to answer.
var optionsTimeout = 5 * time.Second

var (
	optionsMutex sync.Mutex
	optionsCache = make(map[probeKey]OptionList)
)

// Options returns the options of this engine: what `--help-json` reports for an azpepoze build, otherwise the built-in list.
func Options(execPath string) OptionList {
	if !Detect(execPath) {
		return builtinOptions
	}

	optionsMutex.Lock()
	defer optionsMutex.Unlock()

	key, err := keyForExecutable(execPath)
	if err != nil {
		return builtinOptions
	}
	if cached, exists := optionsCache[key]; exists {
		return cached
	}

	list, timedOut := readHelpJSON(execPath)
	if timedOut {
		logger.Printf("linux-wallpaperengine --help-json timed out; will read it again next time")
		return builtinOptions
	}
	optionsCache[key] = list
	return list
}

// readHelpJSON runs `--help-json --version`; it reports the engine's list, or the built-in list when the output is not usable, and whether it timed out.
func readHelpJSON(execPath string) (OptionList, bool) {
	// Engine 0.3.1 and older ignore --help-json and start a wallpaper; --version makes them print the version and exit.
	output, timedOut, err := runEngine(execPath, optionsTimeout, "--help-json", "--version")
	if err != nil {
		return builtinOptions, timedOut
	}
	list, ok := parseOptionList(output)
	if !ok {
		return builtinOptions, false
	}
	return list, false
}

// parseOptionList decodes an option list; it reports whether the list is schema 1 and has at least one group.
func parseOptionList(data []byte) (OptionList, bool) {
	var list OptionList
	if json.Unmarshal(data, &list) != nil {
		return OptionList{}, false
	}
	return list, list.Schema == 1 && len(list.Groups) > 0
}

func mustParseOptionList(data []byte) OptionList {
	list, ok := parseOptionList(data)
	if !ok {
		panic("builtin-options.json is not a valid option list")
	}
	return list
}

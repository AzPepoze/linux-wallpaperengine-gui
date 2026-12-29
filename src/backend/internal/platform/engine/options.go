package engine

import (
	_ "embed"
	"encoding/json"
	"strings"
	"sync"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

type Option struct {
	Names       []string `json:"names"`
	Kind        string   `json:"kind"`
	Value       string   `json:"value,omitempty"`
	Default     string   `json:"default"`
	Choices     []string `json:"choices,omitempty"`
	Description string   `json:"description"`
	Setting     bool     `json:"setting"`
	Live        bool     `json:"live"`
	Custom      bool     `json:"custom"`
}

type OptionGroup struct {
	ID      string   `json:"id"`
	Title   string   `json:"title"`
	Options []Option `json:"options"`
}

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

func (option Option) LongName() string {
	for _, name := range option.Names {
		if strings.HasPrefix(name, "--") {
			return name
		}
	}
	return ""
}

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

// --help-json looks for GPUs, so it can take longer than a plain reply.
var optionsTimeout = 5 * time.Second

var (
	optionsMutex sync.Mutex
	optionsCache = make(map[probeKey]OptionList)
)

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

package config

import (
	"encoding/json"
	"os"
	"path/filepath"
	"reflect"
	"sync"
	"testing"
	"time"
)

// ============================
// Helpers
// ============================

// useTempConfig points ConfigPath at a new config.json in a temp folder, optionally holding content.
func useTempConfig(t *testing.T, content string) string {
	t.Helper()
	originalConfigPath := ConfigPath
	t.Cleanup(func() { ConfigPath = originalConfigPath })

	dir := t.TempDir()
	ConfigPath = filepath.Join(dir, "config.json")
	if content != "" {
		if err := os.WriteFile(ConfigPath, []byte(content), 0644); err != nil {
			t.Fatal(err)
		}
	}
	return ConfigPath
}

func rawObject(t *testing.T, content string) map[string]json.RawMessage {
	t.Helper()
	var raw map[string]json.RawMessage
	if err := json.Unmarshal([]byte(content), &raw); err != nil {
		t.Fatal(err)
	}
	return raw
}

func readFileText(t *testing.T, path string) string {
	t.Helper()
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	return string(data)
}

// fileEngineOptions decodes the engineOptions object of the config file at path.
func fileEngineOptions(t *testing.T, path string) map[string]any {
	t.Helper()
	var file struct {
		EngineOptions map[string]any `json:"engineOptions"`
	}
	if err := json.Unmarshal([]byte(readFileText(t, path)), &file); err != nil {
		t.Fatal(err)
	}
	return file.EngineOptions
}

// oldConfigAllKeys sets every old engine key to a non-default value.
const oldConfigAllKeys = `{
	"FPS": 30, "SILENCE": true, "volume": 42.5, "noAutomute": true,
	"noAudioProcessing": true, "scaling": "fill", "clamping": "border",
	"layer": "top", "transition": "fade", "transitionDuration": 700,
	"transitionMode": "random", "disableMouse": true, "disableParallax": true,
	"disableParticles": true, "fullscreenPauseOnlyActive": true,
	"fullscreenPauseIgnoreAppIds": ["app.one", "app.two"],
	"noFullscreenPause": true, "customArgs": "--x", "customArgsEnabled": true,
	"screenshot": "/tmp/shot.png", "screenshotDelay": 9, "dumpStructure": true
}`

var allKeysOptions = map[string]any{
	"--fps":                           30.0,
	"--silent":                        true,
	"--volume":                        42.5,
	"--noautomute":                    true,
	"--no-audio-processing":           true,
	"--scaling":                       "fill",
	"--clamp":                         "border",
	"--layer":                         "top",
	"--transition":                    "fade",
	"--transition-duration":           700.0,
	"--transition-mode":               "random",
	"--disable-mouse":                 true,
	"--disable-parallax":              true,
	"--disable-particles":             true,
	"--fullscreen-pause-only-active":  true,
	"--fullscreen-pause-ignore-appid": []any{"app.one", "app.two"},
}

// ============================
// Tests
// ============================

func TestMoveKeepsEveryOldValue(t *testing.T) {
	raw := rawObject(t, oldConfigAllKeys)
	got := moveLegacyEngineOptions(raw)
	if !reflect.DeepEqual(got, allKeysOptions) {
		t.Fatalf("moved options = %#v\nwant %#v", got, allKeysOptions)
	}
}

func TestMoveWithNoOldKeysGivesDefaults(t *testing.T) {
	got := moveLegacyEngineOptions(rawObject(t, `{}`))
	want := map[string]any{"--fps": 60.0, "--volume": 100.0, "--layer": "bottom"}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("moved options = %#v, want %#v", got, want)
	}
}

func TestMoveLeavesOutOffAndUnusableValues(t *testing.T) {
	raw := rawObject(t, `{
		"FPS": 0, "SILENCE": false, "volume": null, "scaling": "",
		"layer": "", "transitionDuration": 0, "fullscreenPauseIgnoreAppIds": [],
		"noAutomute": "yes", "disableMouse": false
	}`)
	got := moveLegacyEngineOptions(raw)
	want := map[string]any{"--fps": 60.0}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("moved options = %#v, want %#v", got, want)
	}
}

func TestMoveReadsFileOnceAndKeepsOtherKeys(t *testing.T) {
	path := useTempConfig(t, oldConfigAllKeys)

	conf, err := ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	if !reflect.DeepEqual(conf.EngineOptions, allKeysOptions) {
		t.Fatalf("EngineOptions = %#v, want %#v", conf.EngineOptions, allKeysOptions)
	}
	if conf.CustomArgs != "--x" || !conf.CustomArgsEnabled || conf.Screenshot != "/tmp/shot.png" ||
		conf.ScreenshotDelay != 9 || !conf.DumpStructure || !conf.NoFullscreenPause {
		t.Fatalf("other keys changed: %+v", conf)
	}
	if !reflect.DeepEqual(fileEngineOptions(t, path), normalizedJSON(t, allKeysOptions)) {
		t.Fatalf("file engineOptions = %#v", fileEngineOptions(t, path))
	}
}

func normalizedJSON(t *testing.T, value map[string]any) map[string]any {
	t.Helper()
	encoded, err := json.Marshal(value)
	if err != nil {
		t.Fatal(err)
	}
	var out map[string]any
	if err := json.Unmarshal(encoded, &out); err != nil {
		t.Fatal(err)
	}
	return out
}

func TestBackupIsOriginalBytesAndNotReplaced(t *testing.T) {
	path := useTempConfig(t, oldConfigAllKeys)
	if _, err := ReadConfig(); err != nil {
		t.Fatal(err)
	}
	if got := readFileText(t, path+".bak"); got != oldConfigAllKeys {
		t.Fatalf("backup bytes differ from the original file")
	}

	secondOld := `{"FPS": 15}`
	if err := os.WriteFile(path, []byte(secondOld), 0644); err != nil {
		t.Fatal(err)
	}
	if _, err := ReadConfig(); err != nil {
		t.Fatal(err)
	}
	if got := readFileText(t, path+".bak"); got != oldConfigAllKeys {
		t.Fatalf("backup was replaced by a second move")
	}
	if got := fileEngineOptions(t, path)["--fps"]; got != 15.0 {
		t.Fatalf("second move --fps = %v, want 15", got)
	}
}

func TestConcurrentReadsMoveOnce(t *testing.T) {
	path := useTempConfig(t, oldConfigAllKeys)

	const readers = 20
	var wg sync.WaitGroup
	results := make(chan map[string]any, readers)
	failures := make(chan error, readers)
	for range readers {
		wg.Add(1)
		go func() {
			defer wg.Done()
			conf, err := ReadConfig()
			if err != nil {
				failures <- err
				return
			}
			results <- conf.EngineOptions
		}()
	}
	wg.Wait()
	close(results)
	close(failures)
	for err := range failures {
		t.Fatal(err)
	}
	for options := range results {
		if !reflect.DeepEqual(options, allKeysOptions) {
			t.Fatalf("concurrent read = %#v", options)
		}
	}
	if got := readFileText(t, path+".bak"); got != oldConfigAllKeys {
		t.Fatalf("backup bytes differ after concurrent reads")
	}
	if !reflect.DeepEqual(fileEngineOptions(t, path), normalizedJSON(t, allKeysOptions)) {
		t.Fatalf("file after concurrent reads is not the moved shape")
	}
}

func TestNewConfigGetsDefaultEngineOptions(t *testing.T) {
	path := useTempConfig(t, "")
	conf, err := ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	want := map[string]any{"--fps": 60.0, "--volume": 100.0, "--layer": "bottom"}
	if !reflect.DeepEqual(conf.EngineOptions, want) {
		t.Fatalf("new config EngineOptions = %#v, want %#v", conf.EngineOptions, want)
	}
	if _, err := os.Stat(path + ".bak"); !os.IsNotExist(err) {
		t.Fatalf("backup created for a new config: %v", err)
	}
}

func TestSymlinkedConfigWritesTarget(t *testing.T) {
	path := useTempConfig(t, oldConfigAllKeys)
	targetPath := filepath.Join(filepath.Dir(path), "real-config.json")
	if err := os.Rename(path, targetPath); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(targetPath, path); err != nil {
		t.Fatal(err)
	}

	conf, err := ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	conf.CustomArgs = "--changed"
	if err := WriteConfig(conf); err != nil {
		t.Fatal(err)
	}

	info, err := os.Lstat(path)
	if err != nil {
		t.Fatal(err)
	}
	if info.Mode()&os.ModeSymlink == 0 {
		t.Fatal("config.json is no longer a symlink")
	}
	if got := fileEngineOptions(t, targetPath)["--fps"]; got != 30.0 {
		t.Fatalf("target --fps = %v, want 30", got)
	}
}

func TestNullEngineOptionSurvivesSave(t *testing.T) {
	path := useTempConfig(t, `{"engineOptions": {"--volume": null, "--fps": 30}}`)
	conf, err := ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	if err := WriteConfig(conf); err != nil {
		t.Fatal(err)
	}
	options := fileEngineOptions(t, path)
	value, present := options["--volume"]
	if !present || value != nil {
		t.Fatalf("--volume = %v (present %v), want null kept", value, present)
	}
	if _, present := options["--layer"]; present {
		t.Fatal("--layer appeared although the file did not have it")
	}
}

func TestWriteKeepsExistingFileMode(t *testing.T) {
	path := useTempConfig(t, `{"engineOptions": {"--fps": 30}}`)
	if err := os.Chmod(path, 0600); err != nil {
		t.Fatal(err)
	}
	conf, err := ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	if err := WriteConfig(conf); err != nil {
		t.Fatal(err)
	}
	info, err := os.Stat(path)
	if err != nil {
		t.Fatal(err)
	}
	if info.Mode().Perm() != 0600 {
		t.Fatalf("mode = %v, want 0600", info.Mode().Perm())
	}
}

func TestFailedBackupWritesNothingAndKeepsValuesInMemory(t *testing.T) {
	path := useTempConfig(t, oldConfigAllKeys)
	dir := filepath.Dir(path)
	if err := os.Chmod(dir, 0500); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = os.Chmod(dir, 0755) })

	conf, err := ReadConfig()
	if err != nil {
		t.Fatal(err)
	}
	if conf.EngineOptions["--fps"] != 30.0 {
		t.Fatalf("moved --fps not kept in memory: %#v", conf.EngineOptions)
	}
	if got := readFileText(t, path); got != oldConfigAllKeys {
		t.Fatal("config.json changed although the backup could not be written")
	}
	if _, err := os.Stat(path + ".bak"); !os.IsNotExist(err) {
		t.Fatalf("backup exists after a failed write: %v", err)
	}
}

// useDialog replaces the corrupt-config dialog for one test.
func useDialog(t *testing.T, dialog func() corruptConfigAction) {
	t.Helper()
	original := showCorruptConfigDialog
	showCorruptConfigDialog = dialog
	t.Cleanup(func() {
		showCorruptConfigDialog = original
		clearCorruptConfigPrompt()
	})
}

func TestBlockedDialogDoesNotBlockConfigAccess(t *testing.T) {
	path := useTempConfig(t, `{"FPS": `)
	release := make(chan struct{})
	entered := make(chan struct{})
	useDialog(t, func() corruptConfigAction {
		close(entered)
		<-release
		return cancelCorruptConfigAction
	})

	firstDone := make(chan struct{})
	go func() {
		defer close(firstDone)
		_, _ = ReadConfig()
	}()
	t.Cleanup(func() {
		close(release)
		<-firstDone
	})

	<-entered
	within := func(name string, call func() error) error {
		t.Helper()
		done := make(chan error, 1)
		go func() { done <- call() }()
		select {
		case err := <-done:
			return err
		case <-time.After(time.Second):
			t.Fatalf("%s blocked behind the open dialog", name)
			return nil
		}
	}
	// The corrupt file is still reported as an error, as before; the point is that it returns at once.
	_ = within("second ReadConfig", func() error { _, err := ReadConfig(); return err })
	if err := within("WriteConfig", func() error { return WriteConfig(NewDefaultConfig()) }); err != nil {
		t.Fatalf("WriteConfig: %v", err)
	}
	if got := readFileText(t, path); got == `{"FPS": ` {
		t.Fatal("WriteConfig did not write the file")
	}
}

func TestResetDoesNotOverwriteRepairedFile(t *testing.T) {
	path := useTempConfig(t, `{"FPS": `)
	const repaired = `{"engineOptions": {"--fps": 24}, "customArgs": "--kept"}`
	useDialog(t, func() corruptConfigAction {
		if err := os.WriteFile(path, []byte(repaired), 0644); err != nil {
			t.Fatal(err)
		}
		return resetCorruptConfigAction
	})

	conf, err := ReadConfig()
	if err != nil {
		t.Fatalf("ReadConfig after repair: %v", err)
	}
	if conf.CustomArgs != "--kept" || conf.EngineOptions["--fps"] != 24.0 {
		t.Fatalf("returned config = %+v, want the repaired file", conf)
	}
	if got := readFileText(t, path); got != repaired {
		t.Fatalf("repaired file was overwritten:\n%s", got)
	}
}

func TestWriteThroughDanglingSymlinkKeepsLink(t *testing.T) {
	path := useTempConfig(t, "")
	targetPath := filepath.Join(filepath.Dir(path), "not-yet", "real-config.json")
	if err := os.MkdirAll(filepath.Dir(targetPath), 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(targetPath, path); err != nil {
		t.Fatal(err)
	}

	if err := WriteConfig(NewDefaultConfig()); err != nil {
		t.Fatalf("WriteConfig through dangling link: %v", err)
	}
	info, err := os.Lstat(path)
	if err != nil {
		t.Fatal(err)
	}
	if info.Mode()&os.ModeSymlink == 0 {
		t.Fatal("config.json is no longer a symlink")
	}
	if got := fileEngineOptions(t, targetPath)["--fps"]; got != 60.0 {
		t.Fatalf("target --fps = %v, want 60", got)
	}
}

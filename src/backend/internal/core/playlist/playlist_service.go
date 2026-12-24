package playlist

import (
	"fmt"
	"math/rand"
	"regexp"
	"sync"
	"time"

	"linux-wallpaperengine-gui/src/backend/internal/config"
	"linux-wallpaperengine-gui/src/backend/internal/core/wallpaper"
	"linux-wallpaperengine-gui/src/backend/internal/logger"
)

var (
	knownRootPattern    = regexp.MustCompile(`(?:431960|defaultprojects|myprojects)[/\\]([^/\\]+)[/\\]`)
	parentFolderPattern = regexp.MustCompile(`([^/\\]+)[/\\][^/\\]+$`)
)

const (
	randomAllPlaylist = "Random All"
	GlobalScreen      = "Global"
)

// Session is one running playlist cycle. mutex guards Playlist and Wallpapers, which the
// ticker goroutine reads without service.mutex.
type Session struct {
	Timer      *time.Ticker
	StopChan   chan bool
	PauseChan  chan bool
	ResumeChan chan bool
	UpdateChan chan float64
	Paused     bool
	Playlist   *Playlist
	Wallpapers []string
	mutex      sync.Mutex
}

type Service struct {
	wallpaperService       *wallpaper.Service
	activePlaylistSessions map[string]*Session
	mutex                  sync.Mutex
}

func NewService(wallpaperService *wallpaper.Service) *Service {
	return &Service{
		wallpaperService:       wallpaperService,
		activePlaylistSessions: make(map[string]*Session),
	}
}

// ScreensToResume returns the screens whose playlist cycle starts at app launch.
func ScreensToResume(appConfig config.AppConfig) []string {
	if appConfig.Playlist == "" {
		return nil
	}
	if appConfig.CloneMode {
		return []string{GlobalScreen}
	}
	var screenNames []string
	for _, screen := range appConfig.Screens {
		if screen.Playlist != "" {
			screenNames = append(screenNames, screen.Name)
		}
	}
	return screenNames
}

func (service *Service) StartPlaylistCycle(screenName string) error {
	service.mutex.Lock()
	defer service.mutex.Unlock()

	service.stopPlaylistCycleInternal(screenName)

	appConfig, err := config.ReadConfig()
	if err != nil {
		return fmt.Errorf("failed to read config: %w", err)
	}

	if appConfig.Playlist == "" {
		return fmt.Errorf("no playlist configured")
	}

	var session *Session
	if appConfig.Playlist == randomAllPlaylist {
		wallpapers, err := wallpaper.GetWallpapers()
		if err != nil {
			return fmt.Errorf("failed to get all wallpapers: %w", err)
		}
		var ids []string
		for id := range wallpapers {
			ids = append(ids, id)
		}
		session = &Session{
			Playlist: &Playlist{
				Name: randomAllPlaylist,
				Settings: PlaylistSettings{
					Delay: int(appConfig.PlaylistInterval * 60),
				},
			},
			Wallpapers: ids,
		}
	} else {
		playlists, err := GetPlaylists()
		if err != nil {
			return fmt.Errorf("failed to get playlists: %w", err)
		}

		var selectedPlaylist *Playlist
		for i := range playlists {
			if playlists[i].Name == appConfig.Playlist {
				selectedPlaylist = &playlists[i]
				break
			}
		}

		if selectedPlaylist == nil {
			return fmt.Errorf("playlist '%s' not found", appConfig.Playlist)
		}

		if len(selectedPlaylist.Items) == 0 {
			return fmt.Errorf("playlist '%s' has no wallpapers", appConfig.Playlist)
		}

		session = &Session{
			Playlist:   selectedPlaylist,
			Wallpapers: service.extractWallpaperIDs(selectedPlaylist.Items),
		}
	}

	if len(session.Wallpapers) == 0 {
		return fmt.Errorf("no valid wallpapers found in playlist")
	}

	if err := service.applyRandomPlaylistWallpaper(appConfig, session, screenName); err != nil {
		logger.Error("Failed to apply initial playlist wallpaper: %v", err)
	}

	if session.Playlist.Settings.Delay == 0 {
		logger.Printf("Playlist delay is 0, applied single wallpaper from playlist '%s'", appConfig.Playlist)
		return nil
	}

	interval := time.Duration(session.Playlist.Settings.Delay) * time.Second
	if interval < 1*time.Second {
		interval = 1 * time.Second
	}

	session.Timer = time.NewTicker(interval)
	session.StopChan = make(chan bool)
	session.PauseChan = make(chan bool)
	session.ResumeChan = make(chan bool)
	session.UpdateChan = make(chan float64)
	session.Paused = false

	service.activePlaylistSessions[screenName] = session

	logger.Printf("Started playlist cycle for screen '%s' with playlist '%s' (%d wallpapers), interval: %v",
		screenName, appConfig.Playlist, len(session.Wallpapers), interval)

	go func() {
		for {
			select {
			case <-session.Timer.C:
				if !session.Paused {
					currentConfig, err := config.ReadConfig()
					if err != nil {
						logger.Error("Failed to read config for playlist on screen %s: %v", screenName, err)
						continue
					}
					if err := service.applyRandomPlaylistWallpaper(currentConfig, session, screenName); err != nil {
						logger.Error("Failed to apply playlist wallpaper on screen %s: %v", screenName, err)
					}
				}
			case <-session.PauseChan:
				session.Paused = true
			case <-session.ResumeChan:
				session.Paused = false
			case newIntervalMinutes := <-session.UpdateChan:
				session.Timer.Stop()
				newInterval := time.Duration(newIntervalMinutes * float64(time.Minute))
				if newInterval < 1*time.Second {
					newInterval = 1 * time.Second
				}
				session.Timer = time.NewTicker(newInterval)
				logger.Printf("Updated playlist interval for screen %s to %v", screenName, newInterval)
			case <-session.StopChan:
				return
			}
		}
	}()

	return nil
}

func (service *Service) StopPlaylistCycle(screenName string) {
	service.mutex.Lock()
	defer service.mutex.Unlock()
	service.stopPlaylistCycleInternal(screenName)
}

func (service *Service) stopPlaylistCycleInternal(screenName string) {
	session, exists := service.activePlaylistSessions[screenName]
	if !exists {
		return
	}

	if session.Timer != nil {
		session.Timer.Stop()
	}
	if session.StopChan != nil {
		close(session.StopChan)
	}
	delete(service.activePlaylistSessions, screenName)
	logger.Printf("Stopped playlist cycle for screen '%s'", screenName)
}

func (service *Service) PausePlaylistCycle() {
	service.mutex.Lock()
	defer service.mutex.Unlock()

	for _, session := range service.activePlaylistSessions {
		if session.Timer != nil && session.PauseChan != nil && !session.Paused {
			select {
			case session.PauseChan <- true:
				logger.Printf("Paused playlist cycle")
			default:
			}
		}
	}
}

func (service *Service) ResumePlaylistCycle() {
	service.mutex.Lock()
	defer service.mutex.Unlock()

	for _, session := range service.activePlaylistSessions {
		if session.Timer != nil && session.ResumeChan != nil && session.Paused {
			select {
			case session.ResumeChan <- true:
				logger.Printf("Resumed playlist cycle")
			default:
			}
		}
	}
}

func (service *Service) UpdatePlaylistInterval(screenName string, intervalMinutes float64) error {
	service.mutex.Lock()
	defer service.mutex.Unlock()

	session, exists := service.activePlaylistSessions[screenName]
	if !exists || session.Timer == nil || session.UpdateChan == nil {
		return fmt.Errorf("no playlist is currently running for screen %s", screenName)
	}

	if name := session.playlistName(); name != "" && name != randomAllPlaylist {
		if err := UpdatePlaylistIntervalConfig(name, intervalMinutes); err != nil {
			logger.Printf("Warning: failed to update playlist interval config: %v", err)
		}
	}

	select {
	case session.UpdateChan <- intervalMinutes:
		logger.Printf("Sent interval update signal to screen %s: %f minutes", screenName, intervalMinutes)
		return nil
	case <-time.After(1 * time.Second):
		return fmt.Errorf("timeout sending interval update to screen %s", screenName)
	}
}

// UpdateSessionItems gives every running session of the named playlist the new items.
// The timer is not touched and no wallpaper is applied now; the next change uses the new list.
func (service *Service) UpdateSessionItems(name string, items []string) {
	service.mutex.Lock()
	defer service.mutex.Unlock()

	wallpaperIDs := service.extractWallpaperIDs(items)
	for _, session := range service.activePlaylistSessions {
		session.mutex.Lock()
		if session.Playlist != nil && session.Playlist.Name == name && name != randomAllPlaylist {
			session.Playlist.Items = items
			session.Wallpapers = wallpaperIDs
		}
		session.mutex.Unlock()
	}
}

// RenameSessions gives every running session of the playlist oldName the name newName.
func (service *Service) RenameSessions(oldName, newName string) {
	service.mutex.Lock()
	defer service.mutex.Unlock()

	for _, session := range service.activePlaylistSessions {
		session.mutex.Lock()
		if session.Playlist != nil && session.Playlist.Name == oldName && oldName != randomAllPlaylist {
			session.Playlist.Name = newName
		}
		session.mutex.Unlock()
	}
}

func (session *Session) playlistName() string {
	session.mutex.Lock()
	defer session.mutex.Unlock()
	if session.Playlist == nil {
		return ""
	}
	return session.Playlist.Name
}

// pickRandomWallpaper copies the session's playlist and picks one wallpaper id, under the session lock.
func (session *Session) pickRandomWallpaper() (*Playlist, string, error) {
	session.mutex.Lock()
	defer session.mutex.Unlock()

	if len(session.Wallpapers) == 0 {
		return nil, "", fmt.Errorf("no wallpapers in playlist")
	}
	var playlistCopy *Playlist
	if session.Playlist != nil {
		copied := *session.Playlist
		playlistCopy = &copied
	}
	wallpaperID := session.Wallpapers[rand.Intn(len(session.Wallpapers))]
	return playlistCopy, wallpaperID, nil
}

func refreshRandomAllWallpapers(session *Session) {
	wallpapers, err := wallpaper.GetWallpapers()
	if err != nil {
		return
	}
	var ids []string
	for id := range wallpapers {
		ids = append(ids, id)
	}
	if len(ids) == 0 {
		return
	}
	session.mutex.Lock()
	defer session.mutex.Unlock()
	session.Wallpapers = ids
}

func (service *Service) extractWallpaperIDs(items []string) []string {
	var ids []string
	for _, item := range items {
		if id := wallpaperIDFromItem(item); id != "" {
			ids = append(ids, id)
		}
	}
	return ids
}

// wallpaperIDFromItem returns the wallpaper's folder name. In a folder the user added, that is the file's own folder.
func wallpaperIDFromItem(item string) string {
	for _, pattern := range []*regexp.Regexp{knownRootPattern, parentFolderPattern} {
		if matches := pattern.FindStringSubmatch(item); matches != nil {
			return matches[1]
		}
	}
	return ""
}

func (service *Service) applyRandomPlaylistWallpaper(appConfig config.AppConfig, session *Session, screenName string) error {
	if session.playlistName() == randomAllPlaylist {
		refreshRandomAllWallpapers(session)
	}

	playlistCopy, wallpaperID, err := session.pickRandomWallpaper()
	if err != nil {
		return err
	}

	updatedConfig := appConfig
	if screenName == GlobalScreen {
		globalWallpaper := wallpaperID
		updatedConfig.GlobalWallpaper = &globalWallpaper
	} else {
		screenUpdated := false
		for i := range updatedConfig.Screens {
			if updatedConfig.Screens[i].Name == screenName {
				updatedConfig.Screens[i].Wallpaper = &wallpaperID
				if playlistCopy != nil {
					updatedConfig.Screens[i].Playlist = playlistCopy.Name
					updatedConfig.Screens[i].PlaylistInterval = float64(playlistCopy.Settings.Delay) / 60.0
				}
				screenUpdated = true
				break
			}
		}
		if !screenUpdated {
			return fmt.Errorf("screen '%s' not found in config", screenName)
		}
	}

	if err := config.WriteConfig(updatedConfig); err != nil {
		return fmt.Errorf("failed to update config: %w", err)
	}

	if err := service.wallpaperService.ApplyWallpapers(); err != nil {
		return fmt.Errorf("failed to apply wallpapers: %w", err)
	}

	logger.Printf("Applied random playlist wallpaper '%s' to screen '%s'", wallpaperID, screenName)
	return nil
}

func (session *Session) status() map[string]interface{} {
	session.mutex.Lock()
	defer session.mutex.Unlock()

	screenStatus := map[string]interface{}{
		"active": session.Timer != nil,
	}
	if session.Playlist != nil {
		screenStatus["playlist"] = session.Playlist.Name
		screenStatus["wallpaperCount"] = len(session.Wallpapers)
	}
	return screenStatus
}

func (service *Service) GetPlaylistStatus() map[string]interface{} {
	service.mutex.Lock()
	defer service.mutex.Unlock()

	status := make(map[string]interface{})

	for screenName, session := range service.activePlaylistSessions {
		status[screenName] = session.status()
	}

	if len(status) == 0 {
		return map[string]interface{}{}
	}

	return status
}

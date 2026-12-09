package wallpaper

import (
	"encoding/json"
	"fmt"
)

// FlexibleString is a string that also accepts JSON numbers.
// project.json files store some fields (workshopid, version) as numbers (e.g. 922746215, 4)
// and others as strings (e.g. "2149274797", "1.2").
type FlexibleString string

func (value *FlexibleString) UnmarshalJSON(data []byte) error {
	var s string
	if err := json.Unmarshal(data, &s); err == nil {
		*value = FlexibleString(s)
		return nil
	}
	var n json.Number
	if err := json.Unmarshal(data, &n); err == nil {
		*value = FlexibleString(n.String())
		return nil
	}
	return fmt.Errorf("value must be a string or number, got: %s", string(data))
}

func (value FlexibleString) MarshalJSON() ([]byte, error) {
	return json.Marshal(string(value))
}

type WallpaperProjectData struct {
	Title         string                 `json:"title"`
	Description   string                 `json:"description,omitempty"`
	File          string                 `json:"file"`
	Preview       string                 `json:"preview"`
	Type          string                 `json:"type"`
	Tags          []string               `json:"tags,omitempty"`
	Version       FlexibleString         `json:"version,omitempty"`
	WorkshopID    FlexibleString         `json:"workshopid,omitempty"`
	ContentRating string                 `json:"contentrating,omitempty"`
	Approved      bool                   `json:"approved,omitempty"`
	General       map[string]interface{} `json:"general,omitempty"`
}

type WallpaperData struct {
	ProjectData          *WallpaperProjectData `json:"projectData"`
	PreviewPath          string                `json:"previewPath,omitempty"`
	InstallDate          int64                 `json:"installDate,omitempty"`
	FolderPath           string                `json:"folderPath,omitempty"`
	ThumbPath            string                `json:"thumbPath,omitempty"`
	StripPath            string                `json:"stripPath,omitempty"`
	PosterPath           string                `json:"posterPath,omitempty"`
	StripFrameWidth      int                   `json:"stripFrameWidth,omitempty"`
	StripFrameHeight     int                   `json:"stripFrameHeight,omitempty"`
	StripCols            int                   `json:"stripCols,omitempty"`
	StripFrameCount      int                   `json:"stripFrameCount,omitempty"`
	StripFrameDurationMs int                   `json:"stripFrameDurationMs,omitempty"`
	StripLoopCount       int                   `json:"stripLoopCount,omitempty"`
}

type Wallpaper struct {
	WallpaperData
	FolderName string `json:"folderName"`
}

type PropertyType string

const (
	Slider    PropertyType = "slider"
	Boolean   PropertyType = "boolean"
	Bool      PropertyType = "bool"
	ComboList PropertyType = "combolist"
	Combo     PropertyType = "combo"
	Color     PropertyType = "color"
	Text      PropertyType = "text"
	TextInput PropertyType = "textinput"
	Group     PropertyType = "group"
	Unknown   PropertyType = "unknown"
)

type WallpaperProperty struct {
	Name        string            `json:"name"`
	Type        PropertyType      `json:"type"`
	Description string            `json:"description"`
	Value       interface{}       `json:"value"`
	Min         *float64          `json:"min,omitempty"`
	Max         *float64          `json:"max,omitempty"`
	Step        *float64          `json:"step,omitempty"`
	Options     map[string]string `json:"options,omitempty"`
}

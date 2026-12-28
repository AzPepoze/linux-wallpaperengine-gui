.pragma library

// ============================
// Config
// ============================

// Known engine options, keyed by long name. Their order and headings come from the engine's settings list.
// reveal: the row is drawn inside the reveal of the No Fullscreen Pause toggle.
// control: "volume" draws a range slider instead of the kind's control.
var knownOptions = {
    "--fps": { labelKey: "settings.general.fpsLimit", descriptionKey: "settings.general.fpsLimitDesc" },
    "--scaling": {
        labelKey: "settings.general.scalingMode",
        descriptionKey: "settings.general.scalingModeDesc",
        choiceKeys: {
            "default": "settings.generalScaling.default",
            "stretch": "settings.generalScaling.stretch",
            "fit": "settings.generalScaling.fit",
            "fill": "settings.generalScaling.fill"
        }
    },
    "--clamp": {
        labelKey: "settings.general.clampingMode",
        descriptionKey: "settings.general.clampingModeDesc",
        choiceKeys: {
            "clamp": "settings.generalClamping.clamp",
            "border": "settings.generalClamping.border",
            "repeat": "settings.generalClamping.repeat"
        }
    },
    "--layer": {
        labelKey: "settings.general.layer",
        descriptionKey: "settings.general.layerDesc",
        choiceKeys: {
            "bottom": "settings.generalLayer.bottom",
            "background": "settings.generalLayer.background",
            "top": "settings.generalLayer.top",
            "overlay": "settings.generalLayer.overlay"
        }
    },
    "--fullscreen-pause-only-active": {
        reveal: "fullscreen",
        labelKey: "settings.general.fullscreenPauseOnlyActive",
        descriptionKey: "settings.general.fullscreenPauseOnlyActiveDesc"
    },
    "--fullscreen-pause-ignore-appid": {
        reveal: "fullscreen",
        labelKey: "settings.general.fullscreenPauseIgnoreAppIds",
        descriptionKey: "settings.general.fullscreenPauseIgnoreAppIdsDesc",
        placeholderKey: "settings.general.fullscreenPauseIgnoreAppIdsPlaceholder"
    },
    "--disable-particles": {
        labelKey: "settings.general.disableParticles",
        descriptionKey: "settings.general.disableParticlesDesc"
    },
    "--transition": {
        labelKey: "settings.general.transitionEffect",
        descriptionKey: "settings.general.transitionEffectDesc",
        defaultLabelKey: "settings.general.transitionEffectDefault",
        choiceKeys: {
            "none": "settings.general.transitionEffectNone",
            "random": "settings.general.transitionEffectRandom"
        },
        choiceLabels: {
            "fade": "Fade",
            "mosaic": "Mosaic",
            "diffuse": "Diffuse",
            "horizontal_slide": "Horizontal Slide",
            "vertical_slide": "Vertical Slide",
            "horizontal_fade": "Horizontal Fade",
            "vertical_fade": "Vertical Fade",
            "clouds": "Clouds",
            "burnt_paper": "Burnt Paper",
            "circular": "Circular",
            "zipper": "Zipper",
            "door": "Door",
            "lines": "Lines",
            "zoom": "Zoom",
            "drip": "Drip",
            "pixelate": "Pixelate",
            "bricks": "Bricks",
            "paint": "Paint",
            "fade_to_black": "Fade to Black",
            "twister": "Twister",
            "black_hole": "Black Hole",
            "crt": "CRT",
            "radial_wipe": "Radial Wipe",
            "glass_shatter": "Glass Shatter",
            "bullets": "Bullets",
            "ice": "Ice",
            "boilover": "Boilover"
        }
    },
    "--transition-duration": {
        labelKey: "settings.general.transitionDuration",
        descriptionKey: "settings.general.transitionDurationDesc"
    },
    "--transition-mode": {
        labelKey: "settings.general.transitionMode",
        descriptionKey: "settings.general.transitionModeDesc",
        defaultLabelKey: "settings.general.transitionModeDefault",
        choiceKeys: {
            "freeze": "settings.general.transitionModeFreeze",
            "continue": "settings.general.transitionModeContinue"
        }
    },
    "--silent": { labelKey: "settings.audio.silenceWallpaper", descriptionKey: "settings.audio.silenceWallpaperDesc" },
    "--volume": { control: "volume", labelKey: "settings.audio.volume", descriptionKey: "settings.audio.volumeDesc" },
    "--noautomute": { labelKey: "settings.audio.noAutomute", descriptionKey: "settings.audio.noAutomuteDesc" },
    "--no-audio-processing": { labelKey: "settings.audio.noAudioProcessing", descriptionKey: "settings.audio.noAudioProcessingDesc" },
    "--disable-mouse": { labelKey: "settings.interaction.disableMouse", descriptionKey: "settings.interaction.disableMouseDesc" },
    "--disable-parallax": { labelKey: "settings.interaction.disableParallax", descriptionKey: "settings.interaction.disableParallaxDesc" },
    "--cover": engineOptionText("cover"),
    "--antialias": engineOptionText("antialias"),
    "--resolution": engineOptionText("resolution"),
    "--downscale": engineOptionText("downscale"),
    "--intro-zoom": engineOptionText("introZoom"),
    "--intro-duration": engineOptionText("introDuration"),
    "--audio-device": engineOptionText("audioDevice"),
    "--pointer": engineOptionText("pointer"),
    "--gpu": engineOptionText("gpu"),
    "--video-ram": engineOptionText("videoRam"),
    "--backend": engineOptionText("backend"),
    "--web-transport": engineOptionText("webTransport"),
    "--no-web-devtools": engineOptionText("noWebDevtools"),
    "--web-devtools-port": engineOptionText("webDevtoolsPort"),
    "--web-devtools-browser": engineOptionText("webDevtoolsBrowser"),
    "--debug": engineOptionText("debug"),
    "--log-level": engineOptionText("logLevel"),
    "--performance-profile": engineOptionText("performanceProfile"),
    "--script-profile": engineOptionText("scriptProfile"),
    "--particle-debug": engineOptionText("particleDebug"),
    "--particle-debug-velocity": engineOptionText("particleDebugVelocity"),
    "--particle-debug-velocity-scale": engineOptionText("particleDebugVelocityScale"),
    "--particle-debug-max-particles": engineOptionText("particleDebugMaxParticles")
}

var pageSections = { engine: "general", audio: "audio", interaction: "interaction", engineAdvanced: "advanced" }

var otherHeading = "Other"

var headingKeys = {
    "Picture": "settings.engineHeading.picture",
    "Quality": "settings.engineHeading.quality",
    "Transition": "settings.engineHeading.transition",
    "Start": "settings.engineHeading.start",
    "System": "settings.engineHeading.system",
    "Web": "settings.engineHeading.web",
    "Debug": "settings.engineHeading.debug",
    "Other": "settings.engineHeading.other",
    "Custom": "settings.engineHeading.custom"
}

// Default choice label for enum options with default "" and no "" choice, when the entry has no defaultLabelKey.
var defaultLabelKey = "settings.generalScaling.default"

var fullscreenHeading = "Picture"

// Words that keep their capitals in an unknown option's title.
var titleCapitals = { gpu: "GPU", ram: "RAM" }

// ============================
// Helpers
// ============================

function engineOptionText(key) {
    return { labelKey: "settings.engineOption." + key, descriptionKey: "settings.engineOption." + key + "Desc" }
}

function longName(option) {
    const names = option.names || []
    for (let i = 0; i < names.length; i++) {
        if (names[i].indexOf("--") === 0)
            return names[i]
    }
    return ""
}

function knownEntry(name) {
    return Object.prototype.hasOwnProperty.call(knownOptions, name) ? knownOptions[name] : null
}

function titleFor(option) {
    const words = longName(option).replace(/^--/, "").split("-")
    return words.map(function (word) {
        if (Object.prototype.hasOwnProperty.call(titleCapitals, word))
            return titleCapitals[word]
        return word.charAt(0).toUpperCase() + word.slice(1)
    }).join(" ")
}

function flattenOptions(groups) {
    const all = []
    for (let g = 0; g < groups.length; g++) {
        const group = groups[g]
        for (let o = 0; o < group.options.length; o++)
            all.push({ group: group, option: group.options[o] })
    }
    return all
}

function makeRow(option) {
    const name = longName(option)
    const entry = knownEntry(name)
    return {
        longName: name,
        option: option,
        entry: entry,
        reveal: entry && entry.reveal ? entry.reveal : ""
    }
}

function listedNames(settingGroups) {
    return settingGroups.reduce((names, group) => names.concat(group.options), [])
}

function optionsNamed(optionGroups, names) {
    const all = flattenOptions(optionGroups).map(item => item.option)
    return names.map(name => all.find(option => longName(option) === name)).filter(option => option !== undefined)
}

function unlistedOptions(optionGroups, settingGroups) {
    const listed = listedNames(settingGroups)
    return flattenOptions(optionGroups)
        .map(item => item.option)
        .filter(option => option.setting === true && listed.indexOf(longName(option)) === -1)
}

function groupFor(optionGroups, settingGroup) {
    const rows = optionsNamed(optionGroups, settingGroup.options).map(option => makeRow(option))
    return {
        section: settingGroup.section,
        heading: settingGroup.heading,
        hasFullscreen: settingGroup.heading === fullscreenHeading,
        rows: rows.filter(row => row.reveal === ""),
        fullscreenRows: rows.filter(row => row.reveal === "fullscreen")
    }
}

function otherGroup(optionGroups, settingGroups) {
    return {
        section: "advanced",
        heading: otherHeading,
        hasFullscreen: false,
        rows: unlistedOptions(optionGroups, settingGroups).map(option => makeRow(option)),
        fullscreenRows: []
    }
}

function pageGroups(optionGroups, settingGroups, page) {
    const section = pageSections[page]
    const groups = settingGroups
        .filter(group => group.section === section)
        .map(group => groupFor(optionGroups, group))
    if (section === "advanced")
        groups.push(otherGroup(optionGroups, settingGroups))
    return groups.filter(group => group.rows.length > 0 || group.fullscreenRows.length > 0)
}

function pageRows(optionGroups, settingGroups, page) {
    return pageGroups(optionGroups, settingGroups, page).reduce((rows, group) => rows.concat(group.rows), [])
}

function rowsNamed(rows, names) {
    return rows.filter(row => names.indexOf(row.longName) !== -1)
}

function rowsExcept(rows, names) {
    return rows.filter(row => names.indexOf(row.longName) === -1)
}

// Rows up to and including the named row; all rows when the name is missing.
function rowsThrough(rows, name) {
    const index = rows.findIndex(row => row.longName === name)
    return index === -1 ? rows : rows.slice(0, index + 1)
}

// Rows after the named row; none when the name is missing.
function rowsAfter(rows, name) {
    const index = rows.findIndex(row => row.longName === name)
    return index === -1 ? [] : rows.slice(index + 1)
}

function headingLabel(heading, tr) {
    return Object.prototype.hasOwnProperty.call(headingKeys, heading) ? tr(headingKeys[heading]) : heading
}

// The option that has this name under any of its spellings, or null.
function findOption(groups, name) {
    const found = flattenOptions(groups).find(item => item.option.names.indexOf(name) !== -1)
    return found ? found.option : null
}

// What an option shows when nothing is stored: the typed default for its kind.
function defaultValue(option) {
    if (option.kind === "flag")
        return false
    if (option.kind === "int" || option.kind === "real")
        return option.default === "" ? null : Number(option.default)
    if (option.kind === "repeat")
        return []
    if (option.kind === "enum" && option.default === "" && hasChoice(option, "default"))
        return "default"
    return option.default
}

function hasChoice(option, value) {
    return (option.choices || []).indexOf(value) !== -1
}

// Choices with a first entry for unset, unless the option has no default "" or already shows "default".
function choicesFor(option, known, tr) {
    const choices = (option.choices || []).map(function (value) {
        return { value: value, label: choiceLabel(value, known, tr) }
    })
    if (option.default !== "" || hasChoice(option, "") || hasChoice(option, "default"))
        return choices
    const label = known && known.defaultLabelKey ? tr(known.defaultLabelKey) : tr(defaultLabelKey)
    return [{ value: "", label: label }].concat(choices)
}

function choiceLabel(value, known, tr) {
    if (known && known.choiceKeys && known.choiceKeys[value] !== undefined)
        return tr(known.choiceKeys[value])
    if (known && known.choiceLabels && known.choiceLabels[value] !== undefined)
        return known.choiceLabels[value]
    return value
}

function labelFor(row, tr) {
    return row.entry ? tr(row.entry.labelKey) : titleFor(row.option)
}

function descriptionFor(row, tr) {
    return row.entry ? tr(row.entry.descriptionKey) : row.option.description
}

function placeholderFor(row, tr) {
    return row.entry && row.entry.placeholderKey ? tr(row.entry.placeholderKey) : ""
}

// Which control draws the row: a name that EngineOptionRows maps to its inline component.
function controlFor(row) {
    if (row.entry && row.entry.control === "volume")
        return "range"
    if (row.option.kind === "string" && (row.option.choices || []).length > 0)
        return "select"
    const controls = { flag: "toggle", int: "input", real: "input", string: "input", enum: "select", repeat: "list" }
    return controls[row.option.kind]
}

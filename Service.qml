import QtQuick
import Quickshell
import Quickshell.Io
import "Schedule.js" as Schedule

QtObject {
  id: root

  readonly property string home: Quickshell.env("HOME")
  readonly property string configDir: home + "/.config/omarchy/theme-scheduler"
  readonly property string configPath: configDir + "/config.json"
  readonly property string currentThemePath: home + "/.local/state/omarchy/current/theme.name"
  // Omarchy's shared location, owned by omarchy-weather-location. Read-only
  // here: the weather panel and its CLI own the format and the writes.
  readonly property string weatherLocationPath: home + Schedule.WEATHER_LOCATION_PATH
  readonly property string themeCatalogScriptPath: decodeURIComponent(
    String(Qt.resolvedUrl("ThemeCatalog.sh")).replace(/^file:\/\//, ""))
  readonly property string timezoneScriptPath: decodeURIComponent(
    String(Qt.resolvedUrl("TimezoneLocation.sh")).replace(/^file:\/\//, ""))
  readonly property string themeApplyScriptPath: decodeURIComponent(
    String(Qt.resolvedUrl("ThemeApply.sh")).replace(/^file:\/\//, ""))

  // FileView only watches the path and performs atomic writes. Limit bytes
  // in the helper, before Quickshell buffers or decodes any file content.
  component SmallFile: FileView {
    id: inputFile
    required property int byteLimit
    signal received(string content, int result)
    preload: false
    watchChanges: true
    printErrors: false
    atomicWrites: true

    readonly property string helper: decodeURIComponent(
      String(Qt.resolvedUrl("ReadSmallFile.sh")).replace(/^file:\/\//, ""))
    property bool pending: false
    function refresh() {
      if (reader.running) pending = true
      else reader.running = true
    }
    onFileChanged: refresh()

    readonly property Process reader: Process {
      command: ["timeout", "3s", "bash", inputFile.helper, inputFile.path, String(inputFile.byteLimit)]
      stdout: StdioCollector {
        id: output
        waitForEnd: true
      }
      onExited: function(exitCode) {
        // An atomic replacement during a read invalidates that result.
        if (inputFile.pending) {
          inputFile.pending = false
          Qt.callLater(inputFile.refresh)
        } else {
          inputFile.received(output.text, exitCode)
        }
      }
    }
  }

  property bool loaded: false
  property bool currentThemeLoaded: false
  property bool enabled: false
  property string dayTheme: Schedule.DEFAULTS.dayTheme
  property string nightTheme: Schedule.DEFAULTS.nightTheme
  property bool randomBackground: Schedule.DEFAULTS.randomBackground
  property int dayStart: Schedule.DEFAULTS.dayStart
  property int nightStart: Schedule.DEFAULTS.nightStart
  property string scheduleMode: Schedule.DEFAULTS.scheduleMode
  // var rather than double: absent coordinates stay null instead of becoming 0,
  // which is a real place off the coast of Africa.
  property var latitude: Schedule.DEFAULTS.latitude
  property var longitude: Schedule.DEFAULTS.longitude
  property int dayOffset: Schedule.DEFAULTS.dayOffset
  property int nightOffset: Schedule.DEFAULTS.nightOffset
  property string lastHandledBoundary: ""

  // Undefined means the lookup is pending. Null means it found no location.
  property var weatherLocation: undefined
  property var timezoneLocation: undefined

  readonly property var resolvedLocation: Schedule.resolveLocation(
    { latitude: root.latitude, longitude: root.longitude },
    root.weatherLocation, root.timezoneLocation)
  readonly property var resolvedLatitude: resolvedLocation.latitude
  readonly property var resolvedLongitude: resolvedLocation.longitude
  readonly property string locationSource: resolvedLocation.source
  readonly property string locationName: resolvedLocation.name
  readonly property string locationSummary: Schedule.locationLabel(resolvedLocation)

  // On startup the fixed fallback can be in a different period. Wait only
  // for sources that could still change the solar schedule.
  readonly property bool scheduleReady: root.scheduleMode !== "solar"
    || root.locationSource === "manual"
    || (root.weatherLocation !== undefined
        && (root.locationSource === "weather" || root.timezoneLocation !== undefined))

  // What would be used if nothing were typed here. The panel needs this even
  // while manual coordinates are winning, to know whether offering to fall back
  // to an inherited location makes any sense.
  readonly property var inheritedLocation: Schedule.resolveLocation(
    null, root.weatherLocation, root.timezoneLocation)
  readonly property bool locationInheritable: inheritedLocation.source !== "none"
  readonly property string inheritedSummary: Schedule.locationLabel(inheritedLocation)

  property var themes: []
  property bool themesLoaded: false
  readonly property var dayThemeOptions: Schedule.themeOptions(themes, Schedule.RANDOM_LIGHT)
  readonly property var nightThemeOptions: Schedule.themeOptions(themes, Schedule.RANDOM_DARK)
  property string currentTheme: "Unknown"
  property date now: new Date()
  property bool switchBusy: false
  property bool selectionApplyPending: false
  property string pendingTheme: ""
  property bool pendingRandomBackground: false
  property string pendingBoundary: ""
  property string lastError: ""
  property string lastAction: ""

  readonly property string period: Schedule.periodAt(now, effectiveConfig())
  readonly property string desiredSelection: Schedule.desiredTheme(now, effectiveConfig())
  readonly property string desiredTheme: Schedule.selectionLabel(desiredSelection)
  readonly property string nextSwitchText: Schedule.nextSwitchText(now, effectiveConfig())

  // Every one of these depends on `now`, so the minute tick re-derives them.
  // Nothing caches a boundary, which is what lets solar times move at midnight
  // without the schedule holding yesterday's answer.
  readonly property var boundaries: Schedule.effectiveBoundaries(now, effectiveConfig())
  readonly property bool solarActive: boundaries.mode === "solar"
  readonly property var solarToday: Schedule.solarEvents(
    now, root.resolvedLatitude, root.resolvedLongitude)
  readonly property bool solarAvailable: solarToday !== null
  readonly property int sunriseMinutes: solarToday ? solarToday.sunriseMinutes : -1
  readonly property int sunsetMinutes: solarToday ? solarToday.sunsetMinutes : -1
  readonly property string sunriseText: solarToday
    ? Schedule.timeLabel(solarToday.sunriseMinutes) : "--:--"
  readonly property string sunsetText: solarToday
    ? Schedule.timeLabel(solarToday.sunsetMinutes) : "--:--"
  readonly property string dayStartText: Schedule.timeLabel(boundaries.dayStart)
  readonly property string nightStartText: Schedule.timeLabel(boundaries.nightStart)

  // Why solar is not in force while it is selected, for the panel to explain.
  readonly property string solarNotice: root.scheduleMode !== "solar" || root.solarActive ? ""
    : (root.resolvedLatitude === null || root.resolvedLongitude === null
      ? "No location is set anywhere on this system yet. Enter coordinates below."
      : "The sun does not set cleanly here today. Using the fixed times below.")

  // What gets persisted: the coordinates the user typed, blank included. The
  // inherited fallback is deliberately absent so it is never frozen into the
  // file, and keeps tracking its source when that source changes.
  function currentConfig() {
    return {
      enabled: root.enabled,
      dayTheme: root.dayTheme,
      nightTheme: root.nightTheme,
      randomBackground: root.randomBackground,
      dayStart: root.dayStart,
      nightStart: root.nightStart,
      scheduleMode: root.scheduleMode,
      latitude: root.latitude,
      longitude: root.longitude,
      dayOffset: root.dayOffset,
      nightOffset: root.nightOffset,
      lastHandledBoundary: root.lastHandledBoundary
    }
  }

  // What gets evaluated: the same config with the resolved coordinates dropped
  // in. Everything that turns a date into a boundary goes through this, so the
  // inherited location behaves exactly like a typed one.
  function effectiveConfig() {
    var config = root.currentConfig()
    config.latitude = root.resolvedLatitude
    config.longitude = root.resolvedLongitude
    return config
  }

  function rejectConfig(message) {
    root.loaded = false
    root.enabled = false
    root.selectionApplyPending = false
    root.lastError = message
  }

  function applyConfig(text) {
    var parsed = {}
    try { parsed = text && text.trim() ? JSON.parse(text) : {} }
    catch (error) {
      root.rejectConfig("Invalid config.json. Repair the file to resume scheduling.")
      return
    }
    if (!root.loaded) root.lastError = ""
    var config = Schedule.normalize(parsed)
    root.enabled = config.enabled
    root.dayTheme = config.dayTheme
    root.nightTheme = config.nightTheme
    root.randomBackground = config.randomBackground
    root.dayStart = config.dayStart
    root.nightStart = config.nightStart
    root.scheduleMode = config.scheduleMode
    root.latitude = config.latitude
    root.longitude = config.longitude
    root.dayOffset = config.dayOffset
    root.nightOffset = config.nightOffset
    root.lastHandledBoundary = config.lastHandledBoundary
    root.loaded = true
    root.now = new Date()
    Qt.callLater(root.reconcile)
  }

  function saveConfig(patch) {
    // Never replace a file that failed to load with a set of defaults.
    if (!root.loaded) return
    var config = root.currentConfig()
    for (const key in patch) config[key] = patch[key]
    config = Schedule.normalize(config)
    var text = JSON.stringify(config, null, 2) + "\n"
    configFile.setText(text)
    root.applyConfig(text)
  }

  function setEnabled(value) {
    if (!root.loaded) return
    saveConfig({ enabled: value === true })
    if (value === true) Qt.callLater(root.applyNow)
    else {
      root.selectionApplyPending = false
      root.lastAction = "Automatic switching disabled"
    }
  }

  function updateSchedule(patch) {
    if (!root.loaded) return
    root.now = new Date()
    var activeKey = root.period === "day" ? "dayTheme" : "nightTheme"
    var previousTheme = root[activeKey]
    saveConfig(patch)
    root.lastAction = "Schedule saved"
    if (root.enabled && root[activeKey] !== previousTheme) {
      root.selectionApplyPending = true
      Qt.callLater(root.reconcile)
    }
  }

  function refreshThemes() {
    if (!themeListProcess.running) themeListProcess.running = true
  }

  function reconcile() {
    if (!root.loaded || !root.currentThemeLoaded || !root.enabled || !root.scheduleReady || root.switchBusy) return
    root.now = new Date()
    var boundary = Schedule.boundaryToken(root.now, root.effectiveConfig())
    if (boundary === root.lastHandledBoundary && !root.selectionApplyPending) return
    switchSelection(root.desiredSelection, boundary)
  }

  function applyNow() {
    if (!root.loaded || root.switchBusy) return
    root.now = new Date()
    switchSelection(root.desiredSelection,
                    Schedule.boundaryToken(root.now, root.effectiveConfig()))
  }

  function switchSelection(selection, boundary) {
    // Startup config can arrive before the theme catalog. Its completion
    // reconciles again, so wait rather than report an empty random pool.
    if (Schedule.randomMode(selection) && !root.themesLoaded) return
    var target = Schedule.resolveTheme(selection, root.themes,
                                       root.currentTheme, Math.random())
    if (!target) {
      const mode = Schedule.randomMode(selection)
      root.lastError = "No " + mode + " themes declare a mode in colors.toml."
      return
    }
    switchTo(target, boundary)
  }

  function switchTo(theme, boundary) {
    var target = String(theme || "").trim()
    if (!target) {
      root.lastError = "No theme is configured for the current period."
      return
    }

    root.selectionApplyPending = false
    root.pendingTheme = target
    root.pendingRandomBackground = root.randomBackground
    root.pendingBoundary = boundary
    root.lastError = ""

    if (!root.randomBackground && root.currentTheme.toLowerCase() === target.toLowerCase()) {
      root.lastHandledBoundary = boundary
      saveConfig({ lastHandledBoundary: boundary })
      root.lastAction = target + " is already active"
      return
    }

    switchProcess.command = ["bash", root.themeApplyScriptPath, target,
                             root.randomBackground ? "true" : "false"]
    root.switchBusy = true
    switchProcess.running = true
  }

  property Process configDirProcess: Process {
    command: ["mkdir", "-p", root.configDir]
    onExited: {
      // The watcher needs a parent directory even on first install.
      root.configFile.path = root.configPath
      root.configFile.refresh()
    }
  }

  property SmallFile configFile: SmallFile {
    byteLimit: 16384
    onReceived: function(content, result) {
      if (result === 0) root.applyConfig(content)
      else root.rejectConfig("Cannot read config.json. Use a text file of at most 16 KiB.")
    }
  }

  property SmallFile weatherLocationFile: SmallFile {
    path: root.weatherLocationPath
    byteLimit: 16384
    onReceived: function(content, result) {
      root.weatherLocation = result === 0 ? Schedule.parseWeatherLocation(content) : null
    }
  }

  property Process timezoneProcess: Process {
    command: ["timeout", "5s", "bash", root.timezoneScriptPath]
    stdout: StdioCollector {
      id: timezoneOutput
      waitForEnd: true
    }
    // A zone with no entry in the tables, such as UTC, exits 0 printing
    // nothing. That is a real answer — there is no place to put the sun.
    onExited: function(exitCode) {
      root.timezoneLocation = exitCode === 0
        ? Schedule.parseZoneLocation(timezoneOutput.text) : null
    }
  }

  property SmallFile currentThemeFile: SmallFile {
    path: root.currentThemePath
    byteLimit: 1024
    onReceived: function(content, result) {
      root.currentTheme = result === 0 ? Schedule.displayTheme(content) : "Unknown"
      if (!root.currentThemeLoaded) {
        root.currentThemeLoaded = true
        Qt.callLater(root.reconcile)
      }
    }
  }

  property Process themeListProcess: Process {
    command: ["timeout", "10s", "bash", root.themeCatalogScriptPath]
    stdout: SplitParser {
      id: themeListOutput
      property var entries: []
      onRead: function(line) { Schedule.appendTheme(entries, line) }
    }
    onExited: function(exitCode) {
      const catalog = themeListOutput.entries
      themeListOutput.entries = []
      if (exitCode !== 0) {
        root.lastError = "Could not list themes"
        return
      }
      root.themes = catalog
      root.themesLoaded = true
      Qt.callLater(root.reconcile)
    }
  }

  property Process switchProcess: Process {
    stderr: StdioCollector {
      id: switchError
      waitForEnd: true
    }
    onExited: function(exitCode) {
      root.switchBusy = false
      if (exitCode === 0) {
        const applied = root.pendingTheme
        root.lastHandledBoundary = root.pendingBoundary
        root.currentTheme = applied
        root.saveConfig({ lastHandledBoundary: root.pendingBoundary })
        root.lastAction = root.pendingRandomBackground
          ? "Applied " + applied + " with a random wallpaper" : "Switched to " + applied
        root.lastError = ""
        root.currentThemeFile.refresh()
      } else {
        root.lastError = String(switchError.text || "Theme switch failed").trim()
      }
      root.pendingTheme = ""
      root.pendingRandomBackground = false
      root.pendingBoundary = ""
      if (root.selectionApplyPending) Qt.callLater(root.reconcile)
    }
  }

  readonly property SystemClock clock: SystemClock {
    precision: SystemClock.Minutes
    onDateChanged: {
      root.now = date
      root.reconcile()
    }
  }

  // A location arriving after startup, or changing later, moves every boundary.
  // Reconciling makes the schedule catch up the same way it does after sleep.
  onResolvedLocationChanged: Qt.callLater(root.reconcile)
  onScheduleReadyChanged: if (root.scheduleReady) Qt.callLater(root.reconcile)

  Component.onCompleted: {
    root.configDirProcess.running = true
    root.weatherLocationFile.refresh()
    root.currentThemeFile.refresh()
    root.timezoneProcess.running = true
    root.refreshThemes()
  }
}

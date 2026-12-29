import QtQuick
import Quickshell
import Quickshell.Io
import ".." as Scheduler
import "../Schedule.js" as Schedule

ShellRoot {
  id: root
  property int stage: 0
  property int checks: 0
  property double waitUntil: 0
  property string boundary: ""

  Scheduler.Service {
    id: scheduler
    onSwitchBusyChanged: {
      if (switchBusy && root.stage === 0)
        root.check(locationSource === "timezone", "solar startup waits for the timezone")
    }
  }

  Process {
    id: fixture
    onExited: function(exitCode) { root.check(exitCode === 0, "input replacement and preservation") }
  }

  function replaceInputs(mode) {
    fixture.command = ["bash", Quickshell.env("SERVICE_TEST_ROOT") + "/inputs", mode]
    fixture.running = true
  }

  function check(condition, message) {
    if (!condition) {
      console.error("FAIL: " + message)
      Qt.quit()
      return false
    }
    root.checks++
    return true
  }

  function configurePeriod(day) {
    var date = new Date()
    var minute = date.getHours() * 60 + date.getMinutes()
    var before = (minute + 1320) % 1440
    var after = (minute + 120) % 1440
    var config = {
      enabled: true,
      scheduleMode: "fixed",
      dayStart: day ? before : after,
      nightStart: day ? after : before,
      dayTheme: day ? "Test One" : "Test Inactive",
      nightTheme: day ? "Test Inactive" : "Test Recovery",
      randomBackground: false
    }
    root.boundary = Schedule.boundaryToken(date, config)
    config.lastHandledBoundary = root.boundary
    scheduler.saveConfig(config)
  }

  function settled(theme) {
    return !scheduler.switchBusy && scheduler.currentTheme === theme
      && scheduler.lastHandledBoundary === root.boundary
  }

  Timer {
    interval: 30
    running: true
    repeat: true
    onTriggered: {
      if (!scheduler.themesLoaded || Date.now() < root.waitUntil || fixture.running) return
      if (!scheduler.loaded && root.stage < 16) return
      switch (root.stage) {
      case 0:
        if (scheduler.switchBusy || !scheduler.lastHandledBoundary) return
        if (!root.check(scheduler.currentTheme === "Test One", "solar startup applied the theme")) return
        root.configurePeriod(true)
        root.stage++
        break
      case 1:
        if (!root.check(scheduler.period === "day", "day schedule is active")) return
        scheduler.updateSchedule({ nightTheme: "Test Future" })
        root.waitUntil = Date.now() + 250
        root.stage++
        break
      case 2:
        if (!root.check(root.settled("Test One"), "inactive night edit keeps current theme")) return
        scheduler.updateSchedule({ dayTheme: "Test Two" })
        root.stage++
        break
      case 3:
        if (!root.settled("Test Two")) return
        if (!root.check(!scheduler.lastError, "active day edit applies despite handled boundary")) return
        scheduler.updateSchedule({ dayTheme: "Test Two" })
        root.waitUntil = Date.now() + 250
        root.stage++
        break
      case 4:
        if (!root.check(root.settled("Test Two"), "unchanged selection stays settled")) return
        scheduler.updateSchedule({ dayTheme: "Test Three" })
        root.stage++
        break
      case 5:
        if (!scheduler.switchBusy) return
        scheduler.updateSchedule({ dayTheme: "Test Four" })
        scheduler.updateSchedule({ dayTheme: "Test Five" })
        root.stage++
        break
      case 6:
        if (!root.settled("Test Five")) return
        if (!root.check(!scheduler.selectionApplyPending, "latest busy-time edit is applied")) return
        scheduler.updateSchedule({ dayTheme: "Test Fail" })
        root.stage++
        break
      case 7:
        if (!scheduler.switchBusy) return
        scheduler.updateSchedule({ dayTheme: "Test Recovery" })
        root.stage++
        break
      case 8:
        if (!root.settled("Test Recovery")) return
        if (!root.check(!scheduler.lastError, "queued edit survives a failed switch")) return
        scheduler.setEnabled(false)
        scheduler.updateSchedule({ dayTheme: "Test Disabled" })
        root.waitUntil = Date.now() + 250
        root.stage++
        break
      case 9:
        if (!root.check(root.settled("Test Recovery"), "disabled automation saves without applying")) return
        root.configurePeriod(false)
        root.stage++
        break
      case 10:
        if (!root.check(scheduler.period === "night", "night schedule is active")) return
        scheduler.updateSchedule({ dayTheme: "Test Future" })
        root.waitUntil = Date.now() + 250
        root.stage++
        break
      case 11:
        if (!root.check(root.settled("Test Recovery"), "inactive day edit keeps current theme")) return
        scheduler.updateSchedule({ nightTheme: "Test Night" })
        root.stage++
        break
      case 12:
        if (!root.settled("Test Night")) return
        if (!root.check(!scheduler.lastError, "active night edit applies immediately")) return
        scheduler.updateSchedule({ randomBackground: true, nightTheme: Schedule.RANDOM_DARK })
        root.stage++
        break
      case 13:
        if (!root.settled("Test Random")) return
        if (!root.check(!scheduler.lastError, "active random theme and wallpaper apply")) return
        scheduler.applyNow()
        root.stage++
        break
      case 14:
        if (!root.settled("Test Random")) return
        if (!root.check(!scheduler.lastError, "same random theme can shuffle again")) return
        scheduler.setEnabled(false)
        root.waitUntil = Date.now() + 250
        root.stage++
        break
      case 15:
        root.replaceInputs("oversize")
        root.stage++
        break
      case 16:
        if (scheduler.loaded || scheduler.currentTheme !== "Unknown") return
        if (!root.check(!scheduler.enabled && scheduler.lastError.includes("16 KiB"),
                        "an oversized config pauses scheduling")) return
        if (!root.check(scheduler.locationSource === "timezone", "oversized weather uses timezone")) return
        scheduler.setEnabled(true)
        scheduler.updateSchedule({ dayTheme: "Must Not Write" })
        root.waitUntil = Date.now() + 250
        root.stage++
        break
      case 17:
        if (!root.check(!scheduler.enabled && !scheduler.loaded, "invalid config stays protected")) return
        root.replaceInputs("recover")
        root.stage++
        break
      case 18:
        if (!scheduler.loaded || scheduler.currentTheme !== "Recovered"
            || scheduler.locationSource !== "weather") return
        if (!root.check(scheduler.dayTheme === "Recovered" && !scheduler.lastError
                        && scheduler.locationName === "Recovered", "corrected inputs reload")) return
        console.log("ok - service integration: " + root.checks + " checks")
        Qt.quit()
      }
    }
  }

  Timer {
    interval: 15000
    running: true
    onTriggered: {
      console.error("FAIL: service test timed out at stage " + root.stage + ": " + scheduler.lastError)
      Qt.quit()
    }
  }
}

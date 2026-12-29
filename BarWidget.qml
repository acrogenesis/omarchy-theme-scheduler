import QtQuick
import Quickshell.Io
import qs.Ui
import "." as Scheduler
import "Schedule.js" as Schedule

BarWidget {
  id: root
  moduleName: "io.github.acrogenesis.theme-scheduler"

  // The shell supplies the concrete bar through BarWidget's QtObject property.
  readonly property var hostBar: root.bar
  readonly property var scheduler: hostBar && hostBar.shell
    ? hostBar.shell.serviceFor(root.moduleName) : null
  readonly property bool ready: scheduler !== null
  readonly property bool opened: panel.opened

  // Fill the bar's thickness and reserve the button's natural size along it.
  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  function open() { panel.open() }
  function close() { panel.close() }
  function toggle() { panel.toggle() }
  function applyNow() { if (ready) scheduler.applyNow() }

  Scheduler.Panel {
    id: panel
    moduleName: root.moduleName
    bar: root.bar
    anchorItem: button
    hostWidget: root
    service: root.scheduler
  }

  IpcHandler {
    target: root.moduleName

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function applyNow(): void { root.applyNow() }
    function enable(): void { if (root.ready) root.scheduler.setEnabled(true) }
    function disable(): void { if (root.ready) root.scheduler.setEnabled(false) }
    function status(): string {
      if (!root.ready) return "service unavailable"
      var service = root.scheduler
      return "enabled=" + service.enabled
        + " current=" + service.currentTheme
        + " desired=" + service.desiredTheme
        + " next=\"" + service.nextSwitchText + "\""
        + " mode=" + service.scheduleMode
        + " randomBackground=" + service.randomBackground
        + " period=" + service.period
        + (service.scheduleMode === "solar"
          ? " sunrise=" + service.sunriseText
            + " sunset=" + service.sunsetText
            + " location=\"" + service.locationSummary + "\""
          : "")
        + (service.lastError ? " error=\"" + service.lastError + "\"" : "")
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.ready && root.scheduler.period === "day" ? "☀" : "☾"
    dimmed: !root.ready || !root.scheduler.enabled
    active: root.ready && root.scheduler.lastError !== ""
    tooltipText: !root.ready ? "Theme Scheduler unavailable"
      : (root.scheduler.enabled ? Schedule.displayText(root.scheduler.nextSwitchText)
                                : "Theme Scheduler is off")
    onPressed: function(code) {
      if (code === Qt.MiddleButton) root.applyNow()
      else root.toggle()
    }
  }
}

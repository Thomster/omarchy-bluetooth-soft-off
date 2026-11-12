import QtQuick
import Quickshell
import Quickshell.Io

// Headless: keeps "Bluetooth off" from making the adapter disappear.
//
// Omarchy turns Bluetooth off with `rfkill block bluetooth`. On laptops with a
// platform Bluetooth switch (ThinkPad: tpacpi_bluetooth_sw) that block cuts
// power to the whole chip, BlueZ loses its controller, and the bar hides the
// Bluetooth widget, leaving nothing to turn it back on with.
//
// This service follows rfkill events and, whenever a Bluetooth switch changes,
// runs the bundled script, which moves any platform-switch block onto the
// adapter's own hciN switch. Every path that turns Bluetooth off is covered
// (bar, menu, keybinding, `omarchy-bluetooth-power`), without touching
// Omarchy's own code. No bar icon, no UI.
Item {
  id: root

  property var shell: null

  readonly property string script:
    Qt.resolvedUrl("bin/omarchy-bluetooth-soft-off").toString().replace(/^file:\/\//, "")

  // rfkill type 2 is Bluetooth (include/uapi/linux/rfkill.h).
  readonly property int typeBluetooth: 2

  // An event that arrives while the script is running is not dropped: it
  // marks the state dirty and the script runs once more when it finishes.
  property bool dirty: false

  function reconcile() {
    if (reconcileProc.running) {
      dirty = true
      return
    }
    dirty = false
    reconcileProc.running = true
  }

  // Lines look like:
  //   2026-11-12 06:05:31,966088+01:00: idx 0 type 2 op 2 soft 1 hard 0
  // op 0 = add (also sent once per switch when `rfkill event` starts),
  // 1 = remove, 2 = change. Only add/change on a Bluetooth switch matters.
  function handleEvent(line) {
    var m = /idx (\d+) type (\d+) op (\d+) soft (\d+)/.exec(String(line))
    if (!m) return
    if (parseInt(m[2]) !== typeBluetooth) return
    if (parseInt(m[3]) === 1) return
    if (parseInt(m[4]) !== 1) return
    reconcile()
  }

  Process {
    id: eventsProc
    command: ["rfkill", "event"]
    running: true
    stdout: SplitParser {
      onRead: function(line) { root.handleEvent(line) }
    }
    // `rfkill event` only ends if something kills it; start it again.
    onRunningChanged: if (!running) restartTimer.start()
  }

  Timer {
    id: restartTimer
    interval: 2000
    onTriggered: eventsProc.running = true
  }

  Process {
    id: reconcileProc
    command: ["bash", root.script, "reconcile"]
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (text.trim() !== "") console.log(text.trim())
    }
    onRunningChanged: if (!running && root.dirty) root.reconcile()
  }
}

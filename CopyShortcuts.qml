import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "CopyKeys.js" as CopyKeys

Item {
  id: root
  required property var store
  required property bool manage
  readonly property bool active: manage && !!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
  readonly property string owner: Date.now().toString(36) + Math.random().toString(36).slice(2)
  readonly property string assigned: CopyKeys.keys.filter(k => store.ownerOf(k) >= 0).join("")
  property bool registered: false

  function release() {
    if (!registered) return
    registered = false
    Quickshell.execDetached(CopyKeys.command(owner, null))
  }

  onActiveChanged: active ? refresh.restart() : release()
  onAssignedChanged: if (active) refresh.restart()
  Component.onCompleted: if (active) refresh.restart()
  Component.onDestruction: release()

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (root.active && event && event.name === "configreloaded") refresh.restart()
    }
  }
  Connections {
    target: root.store
    function onRetryShortcuts() { if (root.active) refresh.restart() }
  }
  Timer {
    id: refresh
    interval: 180
    onTriggered: {
      if (!root.active) return
      if (query.running || apply.running) restart()
      else query.running = true
    }
  }
  Process {
    id: query
    // Let env return an exit code even if the command is missing.
    command: ["/usr/bin/env", "hyprctl", "-j", "binds"]
    stdout: StdioCollector { id: bindings }
    onExited: code => {
      if (!root.active) return
      if (code !== 0) {
        root.store.shortcutError = !!root.assigned
        console.warn("OmaNote could not read Hyprland shortcuts", code)
        return
      }
      try {
        const busy = CopyKeys.conflicts(JSON.parse(bindings.text))
        root.store.busyKeys = busy
        const wanted = root.assigned.split("").filter(k => !busy.includes(k))
        root.registered = true
        apply.exec(["/usr/bin/env", ...CopyKeys.command(root.owner, wanted)])
      } catch (error) {
        root.store.shortcutError = !!root.assigned
        console.warn("OmaNote could not read Hyprland shortcuts", error)
      }
    }
  }
  Process {
    id: apply
    onExited: code => {
      if (!root.active) return
      root.store.shortcutError = code !== 0 && !!root.assigned
      if (code !== 0) console.warn("OmaNote could not register copy shortcuts", code)
    }
  }
}

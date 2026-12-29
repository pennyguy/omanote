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
    command: ["hyprctl", "-j", "binds"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (!root.active) return
        try {
          const busy = CopyKeys.conflicts(JSON.parse(text))
          root.store.busyKeys = busy
          const wanted = root.assigned.split("").filter(k => !busy.includes(k))
          root.registered = true
          apply.exec(CopyKeys.command(root.owner, wanted))
        } catch (error) {
          console.warn("OmaNote could not read Hyprland shortcuts", error)
        }
      }
    }
  }
  Process {
    id: apply
    onExited: code => {
      if (code !== 0) console.warn("OmaNote could not register copy shortcuts", code)
    }
  }
}

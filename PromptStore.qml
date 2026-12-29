pragma Singleton

import QtQuick
import "CopyKeys.js" as CopyKeys
import QtCore
import Quickshell
import Quickshell.Io

QtObject {
  id: root

  readonly property int capacity: drafts.length
  readonly property string directory: (Quickshell.env("XDG_STATE_HOME")
    || Quickshell.env("HOME") + "/.local/state") + "/omarchy/omanote"
  readonly property Settings preferences: Settings {
    location: "file://" + root.directory + "/preferences.ini"
    property bool farsi: false
    property real zoom: 1
    property bool markdown: true
    property bool tables: true
    property bool arrows: true
    property bool counts: true
    property bool snippets: true
    // Append new keys last. Qt can write defaults for properties it has not read yet.
    property string textDirection: "auto"
    function resetDefaults() {
      zoom = 1
      markdown = tables = arrows = counts = snippets = true
      farsi = false
      textDirection = "auto"
    }
  }
  property var drafts: Array(20).fill("")
  property var info: Array(20).fill({})
  readonly property var order: {
    const indices = info.map((_, i) => i)
    return indices.filter(i => info[i].pinned).concat(indices.filter(i => !info[i].pinned))
  }

  // A shortcut belongs to a note. Removing another note or moving a pin
  // cannot move the shortcut to a different draft.
  readonly property var copyKeys: CopyKeys.keys
  property var busyKeys: []
  property bool shortcutError: false
  property bool clipboardError: false
  signal retryShortcuts()

  function ownerOf(key) {
    return copyKeys.includes(key) ? info.findIndex(note => note.copyKey === key) : -1
  }

  function copyText(key) {
    const index = ownerOf(key)
    return ready && index >= 0 ? drafts[index] : ""
  }

  function assignCopyKey(index, key, expectedOwner) {
    if (!ready || !info[index] || (key !== "" && (!copyKeys.includes(key) || busyKeys.includes(key)))) return false
    const owner = ownerOf(key)
    // Moving an occupied key requires confirmation for that specific owner.
    if (owner >= 0 && owner !== index && owner !== expectedOwner) return false
    const next = info.slice()
    if (owner >= 0) {
      next[owner] = Object.assign({}, next[owner])
      delete next[owner].copyKey
    }
    next[index] = Object.assign({}, next[index])
    if (key) next[index].copyKey = key
    else delete next[index].copyKey
    info = next
    save()
    return true
  }

  function change(index, key, value) {
    if (!ready || !info[index] || (info[index].locked && key === "name")) return
    const next = info.slice()
    next[index] = Object.assign({}, next[index])
    if (key === "appearance") Object.assign(next[index], value)
    else next[index][key] = value
    info = next
    save()
  }

  function add(prompt, pinned) {
    if (!ready) return
    drafts = drafts.concat([""])
    info = info.concat([{prompt:!!prompt,pinned:!!pinned}])
    save()
  }

  function removeEmpty(index) {
    if (!ready || capacity <= 1 || drafts[index] !== "" || info[index].locked) return
    const remaining = histories.slice()
    remaining.splice(index,1)
    histories = remaining
    info = info.filter((_, i) => i !== index)
    drafts = drafts.filter((_, i) => i !== index)
    removed()
    save()
  }

  property bool prepared: false
  property bool ready: false
  property string errorKey: ""
  readonly property int used: drafts.filter(draft => draft.length > 0).length

  // Per-note undo survives panel dismissal and reformatting, not a shell restart.
  // Never write old/deleted text to the state file.
  property var histories: []
  signal removed()
  function snapshot(slot, pos) {
    return {value:drafts[slot], formatted:info[slot].formatted || "", pos:pos}
  }
  function record(slot, value, formatted, at, count, pos) {
    if (!ready || !info[slot] || info[slot].locked) return
    if (drafts[slot] === value && (info[slot].formatted || "") === formatted) return
    const all = histories.slice()
    const h = all[slot] || {back:[],forward:[]}
    const now = Date.now()
    const single = count === 1 && value.length === drafts[slot].length+1
    if (!single || !h.typing || h.pos !== at || now-h.time>650) {
      h.back.push(snapshot(slot,at))
      if (h.back.length>80) h.back.shift()
    }
    h.pos = pos
    h.time = now
    h.typing = single
    h.forward = []
    all[slot] = h
    histories = all
    update(slot,value,formatted)
  }
  function step(slot, forward, pos) {
    const all = histories.slice()
    const h = all[slot]
    if (!ready || !info[slot] || info[slot].locked || !h) return -1
    const from = forward ? h.forward : h.back
    if (!from.length) return -1
    const state = from.pop()
    const target = forward ? h.back : h.forward
    target.push(snapshot(slot,pos))
    h.typing = false
    histories = all
    update(slot,state.value,state.formatted)
    return state.pos
  }

  function update(slot, draft, formatted) {
    if (!ready || !info[slot] || info[slot].locked) return
    if ((info[slot].formatted || "") !== formatted) {
      const metadata = info.slice()
      metadata[slot] = Object.assign({}, metadata[slot])
      if (formatted) metadata[slot].formatted = formatted
      else delete metadata[slot].formatted
      info = metadata
    } else if (drafts[slot] === draft) return
    const next = drafts.slice()
    next[slot] = draft
    drafts = next
    save()
  }

  function save() {
    // Commit each edit atomically, even when dismissal follows the last keystroke.
    file.setText(JSON.stringify({version: 2, drafts: drafts, info: info}))
  }


  property Process prepare: Process {
    running: true
    command: ["mkdir", "-m", "700", "-p", "--", root.directory]
    onExited: function(code) {
      if (code === 0) root.prepared = true
      else root.errorKey = "loadError"
    }
  }

  property FileView file: FileView {
    path: root.prepared ? root.directory + "/prompts.json" : ""
    atomicWrites: true
    preload: true
    blockWrites: true
    printErrors: false
    onLoaded: {
      if (root.ready) return
      try {
        const data = JSON.parse(text())
        const legacy = Array.isArray(data)
        const saved = legacy ? data : data.drafts
        const details = legacy ? Array(saved.length).fill({}) : data.info
        if ((!legacy && data.version !== 2) || !Array.isArray(saved) || !saved.length ||
            saved.some(d => typeof d !== "string") || !Array.isArray(details) ||
            details.length !== saved.length || details.some(d => !d || typeof d !== "object"))
          throw new Error("Invalid prompt data")
        root.drafts = saved
        root.info = details
        root.ready = true
      } catch (error) {
        root.errorKey = "loadError"
      }
    }
    onLoadFailed: function(error) {
      if (root.ready) return
      if (error === FileViewError.FileNotFound) root.ready = true
      else root.errorKey = "loadError"
    }
    onSaved: root.errorKey = ""
    onSaveFailed: root.errorKey = "saveError"
  }
}

import QtQuick
import QtQuick.Controls as Controls
import "Format.js" as Format

Controls.TextArea {
  id: area
  required property var store
  required property int slot
  required property color grid
  required property color heading
  property bool sourceMode: false
  property bool loading: false
  property var projection: null
  property int loadedSlot: -1
  property bool fallback: false
  property bool rejected: false
  property bool initialized: false
  readonly property bool locked: !!(store.info[slot] || {}).locked
  readonly property bool markdown: store.preferences.markdown && !sourceMode
  readonly property bool tables: store.preferences.tables && !sourceMode
  readonly property bool canStepBack: !readOnly && !!store.histories[slot]?.back.length
  readonly property bool canStepForward: !readOnly && !!store.histories[slot]?.forward.length
  signal edited()
  signal copyAll()
  signal menuRequested(real x, real y)

  readOnly: !store.ready || locked
  LayoutMirroring.enabled: false
  readonly property string directionMode: store.preferences.textDirection
  horizontalAlignment: (textFormat === TextEdit.PlainText || !length)
    && Format.direction((store.drafts[slot] || placeholderText).trim().split("\n",1)[0],directionMode) === "rtl"
      ? TextEdit.AlignRight : TextEdit.AlignLeft
  wrapMode: TextEdit.Wrap
  selectByMouse: true
  selectByKeyboard: true
  persistentSelection: true
  background: null

  function plain() {
    return getText(0,length).replace(/[\u2028\u2029]/g,"\n")
  }
  function model(value) {
    return Format.render(value, markdown, tables, grid.toString(), heading.toString(), directionMode)
  }
  function load(pos) {
    if (!initialized || !store.ready || !store.info[slot]) return
    refresh.stop()
    loading = true
    loadedSlot = slot
    const raw = store.drafts[slot]
    const saved = markdown && Format.cleanFormatting(store.info[slot].formatted,directionMode)
    fallback = false
    projection = model(raw)
    if (markdown || tables) {
      textFormat = TextEdit.RichText
      text = saved || projection.html
      if (saved && plain() === raw) projection = Format.render(raw,false,false,"","",directionMode)
      else if (saved) text = projection.html
      fallback = plain() !== projection.visual
    }
    if (fallback || !(markdown || tables)) {
      textFormat = TextEdit.PlainText
      text = raw
      projection = null
    }
    cursorPosition = Math.min(length,Math.max(0,pos || 0))
    loading = false
  }
  function restore(forward) {
    if (readOnly || loadedSlot !== slot) return
    const pos = store.step(slot,forward,cursorPosition)
    if (pos >= 0) { load(pos); edited() }
    forceActiveFocus()
  }
  function change() {
    if (!initialized || loading || readOnly || loadedSlot !== slot) return
    const view = plain()
    const added = Math.max(0,view.length-store.drafts[slot].length)
    const result = projection ? Format.edit(projection,view,cursorPosition,area)
                              : {source:view,at:Math.max(0,cursorPosition-added),count:added}
    if (!result) {
      rejected = true
      refresh.restart()
      return
    }
    rejected = false
    let formatted = ""
    if (projection) {
      const next = model(result.source)
      // Only import clipboard styling when the text itself has no Markdown.
      if (markdown && result.source && (!projection.styled || result.count===view.length) && view===result.source &&
          (store.info[slot].formatted || result.count>1)) {
        formatted = Format.richBody(text)
      }
      const display = formatted ? Format.render(view,false,false,"","",directionMode) : next
      if (display.visual !== view || display.flow !== projection.flow ||
          (formatted && result.count > 1)) refresh.restart()
      if (display.visual === view) projection = display
    }
    store.record(slot,result.source,formatted,result.at,result.count,cursorPosition)
    edited()
  }
  // Rebuild outside QTextDocument's change callback. Ordinary keystrokes
  // don't replace the document, so IME composition and scrolling stay intact.
  Timer {
    id: refresh
    interval: 45
    onTriggered: {
      if (area.inputMethodComposing) { restart(); return }
      const view = area.plain()
      const next = area.model(area.store.drafts[area.slot]).visual
      const tail = view.slice(area.cursorPosition)
      const pos = next.endsWith(tail) ? next.length-tail.length : area.cursorPosition
      area.load(pos)
    }
  }
  onTextChanged: change()
  Component.onCompleted: { initialized = true; load(0) }
  onSlotChanged: { rejected = false; load(0) }
  onMarkdownChanged: load(cursorPosition)
  onTablesChanged: load(cursorPosition)
  onDirectionModeChanged: load(cursorPosition)
  Connections {
    target: area.store
    function onReadyChanged() { area.load(0) }
    function onRemoved() { area.load(0) }
  }
  Keys.onPressed: event => {
    const ctrl = event.modifiers === Qt.ControlModifier
    const redo = event.modifiers === (Qt.ControlModifier | Qt.ShiftModifier)
    if ((ctrl || redo) && (event.key === Qt.Key_Z || event.key === 0x638 || event.nativeScanCode === 52)) {
      restore(redo)
      event.accepted = true
    } else if (ctrl && (event.key === Qt.Key_Y || event.key === 0x63a || event.nativeScanCode === 29)) {
      restore(true)
      event.accepted = true
    } else if (ctrl && event.key === Qt.Key_C && selectionStart===selectionEnd) {
      copyAll()
      event.accepted = true
    } else if (event.key===Qt.Key_Menu || (event.key===Qt.Key_F10 && event.modifiers===Qt.ShiftModifier)) {
      menuRequested(cursorRectangle.x,cursorRectangle.y)
      event.accepted = true
    } else Format.edgeKey(area,event,store.preferences.arrows)
  }
}

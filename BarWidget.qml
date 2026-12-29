import QtQuick
import Quickshell
import Quickshell.Io
import "Format.js" as Format
import QtQuick.Layouts
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "." as Local

BarWidget {
  id: root
  moduleName: "masoud.omanote"
  implicitWidth: trigger.implicitWidth
  implicitHeight: trigger.implicitHeight

  property bool popupOpen: false
  property int selectedSlot: 0
  readonly property var prefs: store.preferences
  readonly property bool fa: prefs.farsi
  function trUi(en, faText) { return fa ? faText : en }
  readonly property var store: Local.PromptStore
  readonly property string notebookIcon: "󰠮"
  readonly property string shortcutErrorText: store.shortcutError
    ? trUi("Copy shortcuts could not be activated. Check Hyprland and retry.",
           "میان‌برهای کپی فعال نشدن. Hyprland رو چک کن و دوباره امتحان کن.") : ""
  readonly property string clipboardErrorText: store.clipboardError
    ? trUi("OmaNote couldn't copy the note. Check wl-clipboard and try again.",
           "یادداشت کپی نشد. بستهٔ wl-clipboard رو چک کن و دوباره امتحان کن.") : ""
  readonly property color paper: Commons.Color.popups.background
  readonly property bool dark: paper.hslLightness < .5
  readonly property color ink: Qt.tint(Commons.Color.popups.text, Qt.alpha(accent, .10))
  readonly property color muted: Qt.alpha(ink, .8)
  readonly property color accent: readable(dark
    ? tones.bright_magenta || tones.color13 || tones.magenta || tones.color5 || Commons.Color.accent
    : tones.magenta || tones.color5 || Commons.Color.accent)
  readonly property color rose: readable(Qt.tint(accent, Qt.alpha(Commons.Color.urgent, .56)))
  readonly property color canvas: Qt.tint(paper, Qt.alpha(accent, dark ? .045 : .06))
  property var tones: ({})
  function readable(c: color): color {
    return Math.abs(c.hslLightness - paper.hslLightness) < .32
      ? Qt.tint(c, Qt.alpha(Commons.Color.popups.text, .65)) : c
  }
  // The shell exposes accent and urgent, but not the theme's magenta stops.
  FileView {
    id: themeColors
    path: Commons.Color.currentThemePath + "/colors.toml"
    printErrors: false
    onLoaded: {
      const colors = {}
      for (const line of text().split("\n")) {
        const match = line.match(/^\s*(bright_magenta|magenta|color5|color13)\s*=\s*["']?(#[\da-fA-F]{6})/)
        if (match) colors[match[1]] = match[2]
      }
      root.tones = colors
    }
    onLoadFailed: root.tones = ({})
  }
  Connections {
    target: Commons.Color
    function onThemeShellValuesChanged() { themeColors.reload() }
    function onAccentChanged() { themeColors.reload() }
  }
  readonly property var details: store.info[selectedSlot] || ({})
  function close() { popupOpen = false }

  // The bar stays loaded when the panel closes. Only the key crosses IPC.
  Commons.ShellIpc {
    id: clipboardIpc
    target: "masoud.omanote"
    function copy(key: string): bool {
      const value = root.store.copyText(key)
      if (!value) return false
      writer.enqueue(value)
      return true
    }
  }

  Local.CopyShortcuts {
    store: root.store
    manage: !!root.bar && clipboardIpc.enabled && root.store.ready
  }

  Process {
    id: writer
    command: ["/usr/bin/env", "/usr/bin/wl-copy", "--type", "text/plain;charset=utf-8"]
    property string pending: ""
    function enqueue(value) {
      pending = value
      startIfIdle()
    }
    function startIfIdle() {
      if (running || !pending) return
      stdinEnabled = true
      running = true
    }
    onStarted: {
      write(pending)
      pending = ""
      stdinEnabled = false
    }
    onExited: code => {
      const firstFailure = code !== 0 && !root.store.clipboardError
      root.store.clipboardError = code !== 0
      if (firstFailure && !root.popupOpen)
        Quickshell.execDetached(["notify-send", "--app-name=OmaNote", "OmaNote", root.clipboardErrorText])
      if (code !== 0) console.warn("OmaNote clipboard write failed", code)
      if (pending) Qt.callLater(writer.startIfIdle)
    }
  }

  readonly property bool opened: popupOpen
  function open() { popupOpen = true }
  function num(n) { if (!fa) return String(n); return String(n).replace(/[0-9]/g, c => "۰۱۲۳۴۵۶۷۸۹"[Number(c)]) }
  function wordCount(text) {
    const n = (text.match(/\S+/g) || []).length
    return num(n) + trUi(n === 1 ? " word" : " words", " واژه")
  }
  function slotTitle(i) { return (store.info[i] || {}).name || root.trUi("Note ","یادداشت ") + num(i+1) }
  readonly property string typeface: "Noto Sans Arabic UI"
  component Label: Text {
    textFormat: Text.PlainText
    font.family: root.typeface
    font.pixelSize: Style.space(14)
    horizontalAlignment: Format.direction(text) === "rtl" ? Text.AlignRight : Text.AlignLeft
    color: root.ink
    elide: Text.ElideRight
    maximumLineCount: 1
  }
  component Action: Button {
    fontFamily: root.typeface
    fontSize: Style.space(14)
    accent: root.accent
    foreground: selected ? root.rose : root.ink
    color: Qt.alpha(selected ? root.rose : root.accent, selected ? (hot ? .27 : .16) : hot || activeFocus ? .14 : 0)
    radius: Style.space(6)
    horizontalPadding: Style.space(9)
    focusable: true
  }
  component SettingsButton: Action {
    iconText: "󰒓"
    Accessible.name: root.trUi("Settings","تنظیمات")
    tooltipText: Accessible.name + "  Ctrl+,"
  }
  component GripBar: Controls.ScrollBar {
    id: grip
    property color tint: root.accent
    readonly property bool expanded: hovered || pressed
    implicitWidth: Style.space(18)
    width: implicitWidth
    height: parent ? parent.height : 0
    padding: 0
    verticalPadding: Style.space(4)
    hoverEnabled: true
    interactive: true
    policy: Controls.ScrollBar.AsNeeded
    visible: size < 1
    minimumSize: Math.min(1, Style.space(38) / Math.max(1, availableHeight))
    z: 5
    background: Item {
      Rectangle {
        anchors.centerIn: parent
        height: grip.availableHeight
        width: Style.space(grip.expanded ? 12 : 8)
        radius: width / 2
        color: Qt.alpha(root.ink, grip.expanded ? .12 : .055)
        Behavior on width { NumberAnimation { duration: 110 } }
      }
    }
    contentItem: Item {
      Rectangle {
        anchors.centerIn: parent
        height: parent.height
        width: Style.space(grip.pressed ? 14 : grip.hovered ? 12 : 8)
        radius: width / 2
        color: Qt.alpha(grip.tint, grip.pressed ? 1 : grip.hovered ? .94 : grip.active ? .85 : .65)
        Behavior on width { NumberAnimation { duration: 110 } }
        Behavior on color { ColorAnimation { duration: 110 } }
        Column {
          anchors.centerIn: parent
          visible: parent.height > Style.space(22)
          spacing: Style.space(2)
          Repeater {
            model: 3
            Rectangle {
              width: Style.space(grip.expanded ? 6 : 4)
              height: Style.space(1)
              radius: 1
              color: Qt.alpha(Commons.Color.popups.background,.85)
            }
          }
        }
      }
    }
  }

  component Field: Controls.TextField {
    horizontalAlignment: Format.direction(text || placeholderText) === "rtl" ? TextInput.AlignRight : TextInput.AlignLeft
    color: root.ink
    font.family: root.typeface
    font.pixelSize: Style.space(14)
    placeholderTextColor: root.muted
    padding: Style.space(8)
    selectByMouse: true
    background: Rectangle { radius: 8; color: Qt.alpha(root.accent, parent.activeFocus ? .14 : .055) }
  }

  WidgetButton {
    id: trigger
    anchors.fill: parent
    bar: root.bar
    text: root.notebookIcon + (root.shortcutErrorText || root.clipboardErrorText ? " !" : "")
    tooltipText: [root.shortcutErrorText, root.clipboardErrorText].filter(Boolean).join("\n")
      || root.trUi("OmaNote · Right-click for copy shortcuts","OmaNote · کلیک راست برای میان‌برهای کپی")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.popupOpen = !root.popupOpen
      else if (mouseButton === Qt.RightButton) {
        root.open()
        Qt.callLater(() => { if (root.popupOpen && popup.loadedContent) popup.loadedContent.showShortcuts() })
      }
    }
  }

  KeyboardPanel {
    id: popup
    borderSpec: Commons.Border.flat(Qt.alpha(root.accent, .78), Style.space(2))
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: fittedContentWidth(Style.space(1140))
    contentHeight: fittedContentHeight(Style.space(610))
    focusTarget: loadedContent ? loadedContent.focusItem : null

    content: FocusScope {
      id: body
      readonly property Item focusItem: editor
      property bool copied: false
      readonly property string draft: root.store.drafts[root.selectedSlot] || ""
      property bool renaming: false
      Keys.onPressed: event => {
        if (event.modifiers !== Qt.ControlModifier || search.activeFocus || renaming || styling) return
        if (event.key===Qt.Key_Z || event.key===Qt.Key_Y) {
          editor.restore(event.key===Qt.Key_Y)
          event.accepted = true
        }
      }
      function renameNote() {
        if (root.details.locked) return
        renaming = true
        nameField.text = root.details.name || ""
        nameField.forceActiveFocus()
        nameField.selectAll()
      }
      function finishRename(commit) {
        if (!renaming) return
        renaming = false
        if (commit) root.store.change(root.selectedSlot,"name",nameField.text.trim())
        editor.forceActiveFocus()
      }
      function toggleFlag(key) {
        root.store.change(root.selectedSlot,key,!root.details[key])
        editor.forceActiveFocus()
      }
      function showShortcuts() {
        menu.visible = false
        settingsOpen = false
        zen = false
        search.clear()
        filterMode = 3
        if (matches.length && !matches.includes(root.selectedSlot)) root.selectedSlot = matches[0]
        editor.forceActiveFocus()
      }
      function openMenu(item, x, y, edit, shortcuts) {
        if (!root.store.ready) return
        const at = item.mapToItem(body,x,y)
        menu.editing = edit
        menu.fromActions = !shortcuts
        menu.choosingKey = !!shortcuts
        menu.pendingKey = ""
        menu.x = Math.max(0,Math.min(body.width-menu.width,at.x))
        menu.anchorY = at.y
        menu.visible = true
        menu.forceActiveFocus()
      }
      function hideMenu() {
        menu.visible = false
        editor.forceActiveFocus()
      }
      MouseArea {
        anchors.fill: parent
        visible: menu.visible
        z: 20
        acceptedButtons: Qt.AllButtons
        onPressed: body.hideMenu()
        onWheel: event => event.accepted = true
      }
      Rectangle {
        id: menu
        property bool editing: false
        property bool choosingKey: false
        property bool fromActions: false
        property string pendingKey: ""
        property int pendingOwner: -1

        function keyOptions() {
          const rows = [{op:"back", title:root.trUi("Back","بازگشت"), hint:"Esc"}]
          if (pendingKey) {
            rows.push({op:"confirm", title:root.trUi("Move shortcut here","انتقال به این یادداشت"), hint:"Super+" + pendingKey})
            return rows
          }
          for (const key of root.store.copyKeys) {
            const owner = root.store.ownerOf(key)
            const current = owner === root.selectedSlot
            const busy = root.store.busyKeys.includes(key)
            rows.push({op:key, enabled:!busy, current:current, hint:"Super+" + key,
              title:busy ? root.trUi("In use by Hyprland","در حال استفاده در سیستم")
                : current ? root.trUi("This note","همین یادداشت")
                : owner < 0 ? root.trUi("Available","آزاد") : root.slotTitle(owner)})
          }
          if (root.details.copyKey)
            rows.push({op:"unbind",title:root.trUi("Remove shortcut","برداشتن میان‌بر")})
          return rows
        }
        function back() {
          if (pendingKey) pendingKey = ""
          else if (choosingKey && fromActions) choosingKey = false
          else body.hideMenu()
        }
        function choose(op) {
          if (op === "back") { back(); return }
          const key = op === "unbind" ? "" : op === "confirm" ? pendingKey : op
          if (root.store.busyKeys.includes(key)) { pendingKey = ""; return }
          const owner = root.store.ownerOf(key)
          if (owner === root.selectedSlot) { body.hideMenu(); return }
          if (owner >= 0 && op !== "confirm") {
            pendingOwner = owner
            pendingKey = key
            return
          }
          if (root.store.assignCopyKey(root.selectedSlot,key,op === "confirm" ? pendingOwner : -1)) {
            if (!key && body.filterMode === 3) body.filterMode = 0
            body.hideMenu()
          } else pendingKey = ""
        }
        property real anchorY: 0
        y: Math.max(0,Math.min(body.height-height,anchorY))
        visible: false
        z: 21
        width: Style.space(260)
        height: menuItems.implicitHeight + Style.space(12)
        radius: Style.space(10)
        color: Qt.tint(root.paper,Qt.alpha(root.accent,.09))
        border.color: Qt.alpha(root.accent,.68)
        Keys.onEscapePressed: back()
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        ColumnLayout {
          id: menuItems
          spacing: 1
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(6)
          Label {
            visible: menu.choosingKey
            Layout.fillWidth: true
            Layout.margins: Style.space(6)
            horizontalAlignment: root.fa ? Text.AlignRight : Text.AlignLeft
            font.bold: true
            color: root.accent
            text: menu.pendingKey
              ? root.trUi("Assigned to ","اختصاص‌یافته به ") + root.slotTitle(menu.pendingOwner)
              : root.trUi("Copy shortcut","میان‌بر کپی")
          }
          Repeater {
            id: menuRows
            model: menu.choosingKey ? menu.keyOptions() : [
              {op:"cut", show:menu.editing, enabled:!editor.readOnly && !!editor.selectedText, title:root.trUi("Cut","برش"), hint:"Ctrl+X"},
              {op:"copy", show:menu.editing, enabled:!!body.draft, title:editor.selectedText ? root.trUi("Copy","کپی") : root.trUi("Copy all","کپی کل متن"), hint:"Ctrl+C"},
              {op:"paste", show:menu.editing, enabled:!editor.readOnly && editor.canPaste, title:root.trUi("Paste","چسباندن"), hint:"Ctrl+V"},
              {op:"name", enabled:!root.details.locked, title:root.trUi("Rename","تغییر نام"), hint:"Ctrl+R"},
              {op:"pinned", title:root.details.pinned ? root.trUi("Unpin","برداشتن سنجاق") : root.trUi("Pin to top","سنجاق به بالا")},
              {op:"prompt", title:root.details.prompt ? root.trUi("Remove from Prompts","حذف از پرامپت‌ها") : root.trUi("Add to Prompts","افزودن به پرامپت‌ها"), hint:"Ctrl+P"},
              {op:"shortcut", title:root.trUi("Copy shortcut","میان‌بر کپی"), hint:root.details.copyKey ? "Super+"+root.details.copyKey : "…"},
              {op:"locked", title:root.details.locked ? root.trUi("Unlock","باز کردن قفل") : root.trUi("Lock editing","قفل ویرایش")},
              {op:"style", title:root.trUi("Color & icon","رنگ و آیکن"), hint:"Ctrl+I"},
              {op:"source", title:editor.sourceMode ? root.trUi("Formatted text","متن قالب‌دار") : root.trUi("Edit source","ویرایش متن خام"), hint:"Ctrl+D"},
              {op:"remove", show:!body.draft && !root.details.locked && root.store.capacity>1, title:root.trUi("Delete empty note","حذف یادداشت خالی")}
            ]
            Action {
              required property var modelData
              Layout.fillWidth: true
              Layout.preferredHeight: Style.space(34)
              visible: modelData.show !== false
              enabled: modelData.enabled !== false
              selected: !!modelData.current || modelData.op === "confirm"
              opacity: enabled ? 1 : .45
              Accessible.name: modelData.title
              RowLayout {
                anchors.fill: parent
                anchors.margins: Style.space(8)
                layoutDirection: root.fa ? Qt.RightToLeft : Qt.LeftToRight
                Label {
                  Layout.fillWidth: true
                  Layout.minimumWidth: 0
                  horizontalAlignment: root.fa ? Text.AlignRight : Text.AlignLeft
                  text: modelData.title
                }
                Label { text: modelData.hint || ""; color: root.muted; font.pixelSize: Style.space(12) }
              }
              onClicked: {
                const op = modelData.op
                if (menu.choosingKey) { menu.choose(op); return }
                if (op==="shortcut") { menu.choosingKey = true; return }
                body.hideMenu()
                if (op==="name") body.renameNote()
                else if (op==="style") body.styling = !body.styling
                else if (op==="source") editor.sourceMode = !editor.sourceMode
                else if (op==="remove") root.store.removeEmpty(root.selectedSlot)
                else if (op==="copy") { if (editor.selectedText) editor.copy(); else body.copyPrompt() }
                else if (op==="cut") editor.cut()
                else if (op==="paste") editor.paste()
                else body.toggleFlag(op)
              }
            }
          }
        }
      }

      function copyPrompt() {
        if (!draft.length) return
        clipboard.text = draft
        clipboard.selectAll()
        clipboard.copy()
        copied = true
        copiedTimer.restart()
      }

      TextEdit { id: clipboard; visible: false; textFormat: TextEdit.PlainText }
      Keys.onEscapePressed: { if (menu.visible) hideMenu(); else if (renaming) finishRename(false); else if (styling) styling = false; else if (settingsOpen) settingsOpen = false; else root.close() }

      Connections {
        target: root
        function onSelectedSlotChanged() {
          body.copied = false
          body.renaming = false
          menu.visible = false
          editor.sourceMode = false
          if (body.matches.includes(root.selectedSlot)) slots.positionViewAtIndex(body.matches.indexOf(root.selectedSlot), ListView.Contain)
          body.focusItem.forceActiveFocus()
        }
      }

      Connections {
        target: root.store
        function onRemoved() {
          if (root.selectedSlot >= root.store.capacity) root.selectedSlot = root.store.capacity - 1
          body.copied = false
        }
      }
      Timer {
        id: copiedTimer
        interval: 1800
        onTriggered: body.copied = false
      }

      Shortcut { sequence: "Ctrl+W"; enabled: root.popupOpen; onActivated: root.close() }
      Shortcut { sequence:"Ctrl+K"; enabled:root.popupOpen; onActivated:body.copyPrompt() }
      Shortcut { sequence:"Ctrl+R"; enabled:root.popupOpen; onActivated:body.renameNote() }
      Shortcut { sequence:"Ctrl+P"; enabled:root.popupOpen; onActivated:body.toggleFlag("prompt") }
      Shortcut { sequence:"Ctrl+D"; enabled:root.popupOpen; onActivated: {editor.sourceMode = !editor.sourceMode; editor.forceActiveFocus()} }
      LayoutMirroring.enabled: false
      LayoutMirroring.childrenInherit: true
      property bool styling: false
      readonly property color noteColor: root.details.tint || root.accent
      onStylingChanged: if (!styling) focusItem.forceActiveFocus()
      Shortcut { sequence: "Ctrl+I"; enabled: root.popupOpen; onActivated: body.styling = !body.styling }
      property bool settingsOpen: false
      onSettingsOpenChanged: if (!settingsOpen) focusItem.forceActiveFocus()
      Shortcut { sequence: "Ctrl+,"; enabled: root.popupOpen; onActivated: body.settingsOpen = !body.settingsOpen }
      property bool zen: false
      property int filterMode: 0
      function normalize(value) {
        return value.toLowerCase().replace(/ي/g,"ی").replace(/ك/g,"ک").replace(/[\s\u200c]+/g," ")
      }
      readonly property var matches: {
        const q = normalize(search.text.trim())
        if (!q && !filterMode) return root.store.order
        const order = filterMode === 3
          ? root.store.copyKeys.map(k => root.store.ownerOf(k)).filter(i => i >= 0)
          : root.store.order
        return order.filter(i => {
          const meta = root.store.info[i]
          if (filterMode === 1 && !meta.prompt || filterMode === 2 && !meta.pinned) return false
          return !q || normalize(root.slotTitle(i) + " " + root.store.drafts[i]).includes(q)
            || (!!meta.copyKey && ("super+" + meta.copyKey.toLowerCase()) === q.replace(/ /g,""))
        })
      }
      function addNote() {
        if (!root.store.ready) return
        settingsOpen = false
        search.clear()
        const bindNew = filterMode === 3
        if (bindNew) filterMode = 0
        root.store.add(filterMode===1,filterMode===2)
        root.selectedSlot = root.store.capacity - 1
        Qt.callLater(() => slots.positionViewAtIndex(matches.indexOf(root.selectedSlot),ListView.Contain))
        editor.forceActiveFocus()
        if (bindNew) body.openMenu(copyKeyButton,0,0,false,true)
      }
      Shortcut { sequence: "Ctrl+N"; enabled: root.popupOpen; onActivated: body.addNote() }
      Shortcut { sequence: "Ctrl+F"; enabled: root.popupOpen; onActivated: {
        body.settingsOpen = false
        body.zen = false
        search.forceActiveFocus()
        search.selectAll()
      } }
      Shortcut { sequence: "Ctrl+E"; enabled: root.popupOpen; onActivated: body.zen = !body.zen }

      Rectangle {
        anchors.fill: parent
        anchors.margins: -popup.padding
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0; color: Qt.tint(root.paper, Qt.alpha(root.accent,.085)) }
          GradientStop { position: .58; color: Qt.tint(root.paper, Qt.alpha(root.accent,.03)) }
          GradientStop { position: 1; color: Qt.tint(root.paper, Qt.alpha(root.rose,.115)) }
        }
      }
      RowLayout {
        anchors.fill: parent
        spacing: Style.space(16)
        ColumnLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          spacing: Style.space(10)
          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(4)
            Action { iconText: "󰅖"; tooltipText: root.trUi("Close","بستن") + "  Ctrl+W"; onClicked: root.close() }
            Action {
              id: lockButton
              enabled: root.store.ready
              selected: !!root.details.locked
              iconText: selected ? "󰌾" : "󰌿"
              tooltipText: selected ? root.trUi("Unlock","باز کردن قفل") : root.trUi("Lock editing","قفل ویرایش")
              Accessible.name: tooltipText
              onClicked: body.toggleFlag("locked")
            }
            Action {
              iconText: body.zen ? "󰘖" : "󰊓"
              tooltipText: root.trUi("Focus mode  Ctrl+E","حالت تمرکز  Ctrl+E")
              selected: body.zen
              onClicked: body.zen = !body.zen
            }
            Label {
              id: titleLabel
              visible: !body.renaming
              Layout.fillWidth: true
              Layout.minimumWidth: 0
              text: (root.details.symbol ? root.details.symbol+"  " : "") + root.slotTitle(root.selectedSlot)
              color: body.noteColor
              font.pixelSize: Style.space(18)
              font.bold: true
              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: mouse => body.openMenu(titleLabel,mouse.x,mouse.y,false)
              }
            }
            Field {
              id: nameField
              visible: body.renaming
              Layout.fillWidth: true
              placeholderText: root.slotTitle(root.selectedSlot)
              onAccepted: body.finishRename(true)
              onEditingFinished: body.finishRename(true)
              Keys.onEscapePressed: body.finishRename(false)
            }
            Action {
              id: more
              iconText: "󰇙"
              tooltipText: root.trUi("Note actions · Right-click","گزینه‌های یادداشت · کلیک راست")
              onClicked: body.openMenu(more,width,height,false)
              onRightClicked: body.openMenu(more,width,height,false)
            }
            SettingsButton {
              visible: body.zen && !body.settingsOpen
              onClicked: body.settingsOpen = true
            }
          }
          RowLayout {
            visible: !!root.shortcutErrorText
            Layout.fillWidth: true
            layoutDirection: root.fa ? Qt.RightToLeft : Qt.LeftToRight
            Label {
              Layout.fillWidth: true
              text: root.shortcutErrorText
              wrapMode: Text.WordWrap
              maximumLineCount: 3
              elide: Text.ElideNone
              color: root.rose
            }
            Action {
              text: root.trUi("Retry shortcuts", "امتحان دوبارهٔ میان‌برها")
              onClicked: root.store.retryShortcuts()
            }
          }
          Label {
            visible: !!root.clipboardErrorText
            Layout.fillWidth: true
            text: root.clipboardErrorText
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideNone
            color: root.rose
          }
          Rectangle {
            visible: body.styling
            Layout.fillWidth: true
            implicitHeight: choices.implicitHeight + Style.space(20)
            color: Qt.alpha(body.noteColor,.055)
            radius: Style.cornerRadius
            border.color: Qt.alpha(body.noteColor,.24)
            ColumnLayout {
              id: choices
              anchors.fill: parent
              anchors.margins: Style.space(10)
              spacing: Style.space(6)
              RowLayout {
                Layout.fillWidth: true
                Label { text: root.trUi("Color","رنگ"); Layout.preferredWidth: Style.space(54) }
                Repeater {
                  model: ["", "#ff808b","#ffad69","#f3d16e","#8adc91","#55dbc6","#70cffa","#87a8ff","#c29bff","#fc99ce"]
                  Action {
                    required property string modelData
                    id: swatch
                    readonly property bool chosen: (root.details.tint || "") === modelData
                    Layout.preferredWidth: Style.space(34)
                    Layout.preferredHeight: Style.space(34)
                    tooltipText: modelData || root.trUi("Theme color","رنگ تم")
                    onClicked: root.store.change(root.selectedSlot, "tint", modelData)
                    Rectangle {
                      anchors.centerIn: parent
                      width: Style.space(26); height: width; radius: width/2
                      color: swatch.modelData || root.accent
                      border.color: root.ink; border.width: swatch.chosen ? 2 : 0
                      Label {
                        anchors.centerIn: parent
                        color: "#202332"
                        font.bold: true
                        text: swatch.chosen ? "✓" : !swatch.modelData ? "A" : ""
                      }
                    }
                  }
                }
                Item { Layout.fillWidth: true }
                Action {
                  text: root.trUi("Reset","بازنشانی")
                  onClicked: root.store.change(root.selectedSlot, "appearance", {tint:"", symbol:""})
                }
                Action { text: root.trUi("Done","تمام"); selected: true; onClicked: body.styling = false }
              }
              RowLayout {
                Layout.fillWidth: true
                Label { text: root.trUi("Icon","آیکن"); Layout.preferredWidth: Style.space(54) }
                Repeater {
                  model: ["","★","♥","⚡","💡","📌","✅","🎯","🚀","💻","✍️","🎬","📚","🤖"]
                  Action {
                    required property string modelData
                    Layout.preferredWidth: Style.space(33)
                    horizontalPadding: 1
                    text: modelData || "∅"
                    fontSize: Style.space(17)
                    foreground: body.noteColor
                    selected: (root.details.symbol || "") === modelData
                    onClicked: root.store.change(root.selectedSlot, "symbol", modelData)
                  }
                }
                Field {
                  Layout.fillWidth: true
                  Layout.minimumWidth: Style.space(72)
                  horizontalAlignment: TextInput.AlignHCenter
                  placeholderText: root.trUi("Custom","دلخواه")
                  maximumLength: 20
                  Layout.maximumWidth: Style.space(90)
                  text: root.details.symbol || ""
                  onTextEdited: root.store.change(root.selectedSlot,"symbol",text.trim())
                  onAccepted: body.styling = false
                }
              }
            }
          }
            Rectangle {
              Layout.fillWidth: true
              Layout.fillHeight: true
              radius: Style.cornerRadius
              color: root.canvas
              border.color: editor.activeFocus ? Qt.alpha(root.accent, 0.55) : Qt.alpha(root.accent, 0.28)

              Controls.ScrollView {
                anchors.fill: parent
                anchors.margins: 1
                clip: true
                contentWidth: availableWidth
                Controls.ScrollBar.vertical: GripBar { tint: body.noteColor }
                Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff

                Local.NoteEditor {
                  id: editor
                  slot: root.selectedSlot
                  store: root.store
                  grid: Qt.tint(root.canvas,Qt.alpha(root.accent,.45))
                  heading: Qt.tint(root.canvas,Qt.alpha(root.accent,.22))
                  placeholderText: root.trUi("Start writing…","اینجا بنویس…")
                  placeholderTextColor: root.muted
                  color: root.ink
                  selectionColor: root.accent
                  selectedTextColor: Commons.Color.popups.background
                  padding: Style.space(20)
                  font.family: root.typeface
                  font.pixelSize: Math.round(Style.space(17) * root.prefs.zoom)
                  Accessible.name: root.slotTitle(root.selectedSlot)
                  onEdited: body.copied = false
                  onCopyAll: body.copyPrompt()
                  onMenuRequested: (x,y) => body.openMenu(editor,x,y,true)
                  MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: mouse => body.openMenu(editor,mouse.x,mouse.y,true)
                  }
                }
              }

              MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.NoButton

                onWheel: function(event) {
                  const steps = event.angleDelta.y / 120 || event.pixelDelta.y / 60
                  event.accepted = !!(event.modifiers & Qt.ControlModifier) && steps !== 0
                  if (event.accepted)
                    root.prefs.zoom = Math.max(0.65, Math.min(3, root.prefs.zoom * Math.pow(1.12, steps)))
                }
              }
            }


          RowLayout {
            Layout.fillWidth: true
            spacing: Style.space(5)
            Action {
              text: body.copied ? root.trUi("Copied","کپی شد") : root.trUi("Copy text","کپی متن")
              iconText: body.copied ? "󰄬" : "󰅍"
              tooltipText: "Ctrl+K"
              selected: true
              enabled: !!body.draft
              onClicked: body.copyPrompt()
              onRightClicked: body.openMenu(copyKeyButton,0,0,false,true)
            }
            Action {
              id: copyKeyButton
              iconText: "󰌌"
              text: root.details.copyKey ? "Super+" + root.details.copyKey : ""
              selected: !!root.details.copyKey
              enabled: root.store.ready
              tooltipText: root.trUi("Copy this note with a global shortcut","تعیین میان‌بر سراسری برای کپی این یادداشت")
              Accessible.name: tooltipText
              onClicked: body.openMenu(copyKeyButton,0,0,false,true)
            }
            Action { iconText: "󰕌"; tooltipText: root.trUi("Undo","واگرد") + "  Ctrl+Z"; enabled: editor.canStepBack; opacity:enabled?1:.4; onClicked: editor.restore(false) }
            Action { iconText: "󰑎"; tooltipText: root.trUi("Redo","انجام دوباره") + "  Ctrl+Y"; enabled: editor.canStepForward; opacity:enabled?1:.4; onClicked: editor.restore(true) }
            Action { iconText: "−"; onClicked: root.prefs.zoom = Math.max(.65,root.prefs.zoom / 1.12) }
            Action { text: Math.round(root.prefs.zoom*100) + "%"; tooltipText: root.trUi("Reset zoom","اندازهٔ اصلی"); onClicked: root.prefs.zoom = 1 }
            Action { iconText: "+"; onClicked: root.prefs.zoom = Math.min(3,root.prefs.zoom * 1.12) }
            Item { Layout.fillWidth: true }
            Action { visible: root.store.errorKey === "saveError"; text: root.trUi("Retry","تلاش دوباره"); onClicked: root.store.save() }
            Label {
              Layout.minimumWidth: 0
              color: root.store.errorKey || editor.rejected ? root.accent : root.muted
              text: root.store.errorKey ? root.trUi("Could not load or save","خطا در خواندن یا ذخیره") : !root.store.ready ? root.trUi("Loading…","در حال بارگیری") :
                (root.details.locked ? root.trUi("Locked","قفل شده") : editor.rejected ? root.trUi("Use source · Ctrl+D","متن خام · Ctrl+D") : editor.sourceMode || editor.fallback ? root.trUi("Source · Ctrl+D","متن خام · Ctrl+D") : root.trUi("Autosave","ذخیرهٔ خودکار")) +
                (root.prefs.counts ? "    ·    " + root.wordCount(body.draft) : "")
            }
          }
        }
        Rectangle {
          visible: !body.zen || body.settingsOpen
          Layout.fillHeight: true
          Layout.preferredWidth: 1
          color: Qt.alpha(root.accent,.23)
        }
        ColumnLayout {
          visible: body.settingsOpen
          Layout.preferredWidth: Math.min(Style.space(314),body.width * .34)
          Layout.maximumWidth: Math.min(Style.space(314),body.width * .34)
          Layout.fillHeight: true
          spacing: Style.space(8)
          RowLayout {
            layoutDirection: root.fa ? Qt.RightToLeft : Qt.LeftToRight
            Label {
              text: root.trUi("Settings", "تنظیمات")
              Layout.fillWidth: true
              horizontalAlignment: root.fa ? Text.AlignRight : Text.AlignLeft
              font.pixelSize: Style.space(20)
              font.bold: true
            }
            Action { text: root.trUi("Done","تمام"); selected: true; onClicked: body.settingsOpen = false }
          }
          Label { text: root.trUi("Interface language","زبان رابط"); color: root.muted; Layout.alignment: root.fa ? Qt.AlignRight : Qt.AlignLeft }
          RowLayout {
            Action { Layout.fillWidth: true; text: "English"; selected: !root.fa; onClicked: root.prefs.farsi = false }
            Action { Layout.fillWidth: true; text: "فارسی"; selected: root.fa; onClicked: root.prefs.farsi = true }
          }
          Label { text: root.trUi("Text direction","جهت متن"); color: root.muted; Layout.alignment: root.fa ? Qt.AlignRight : Qt.AlignLeft }
          RowLayout {
            layoutDirection: root.fa ? Qt.RightToLeft : Qt.LeftToRight
            Repeater {
              model: ["auto", "ltr", "rtl"]
              Action {
                required property string modelData
                Layout.fillWidth: true
                horizontalPadding: Style.space(5)
                text: modelData === "auto" ? root.trUi("Auto","خودکار")
                    : modelData === "ltr" ? root.trUi("LTR","چپ به راست") : root.trUi("RTL","راست به چپ")
                selected: root.prefs.textDirection === modelData
                onClicked: root.prefs.textDirection = modelData
              }
            }
          }
          Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Qt.alpha(root.ink,.14) }
          RowLayout {
            layoutDirection: root.fa ? Qt.RightToLeft : Qt.LeftToRight
            Label {
              text: root.trUi("Text size","اندازهٔ متن")
              Layout.fillWidth: true
              horizontalAlignment: root.fa ? Text.AlignRight : Text.AlignLeft
            }
            Action { iconText: "−"; onClicked: root.prefs.zoom = Math.max(.65,root.prefs.zoom / 1.12) }
            Label { text: root.num(Math.round(root.prefs.zoom*100)) + "%" }
            Action { iconText: "+"; onClicked: root.prefs.zoom = Math.min(3,root.prefs.zoom * 1.12) }
          }
          Repeater {
            model: [
              {key:"tables", title:root.trUi("Editable tables","جدول قابل ویرایش")},
              {key:"markdown", title:root.trUi("Markdown formatting","قالب‌بندی مارک‌داون")},
              {key:"arrows", title:root.trUi("↑ to start, ↓ to end","↑ ابتدای متن، ↓ انتهای متن")},
              {key:"counts", title:root.trUi("Show word count","نمایش تعداد واژه‌ها")},
              {key:"snippets", title:root.trUi("Note text in sidebar","متن یادداشت در فهرست")}
            ]
            RowLayout {
              required property var modelData
              Layout.fillWidth: true
              layoutDirection: root.fa ? Qt.RightToLeft : Qt.LeftToRight
              Label {
                Layout.fillWidth: true
                horizontalAlignment: root.fa ? Text.AlignRight : Text.AlignLeft
                text: modelData.title
              }
              Action {
                selected: root.prefs[modelData.key]
                text: selected ? root.trUi("On","روشن") : root.trUi("Off","خاموش")
                bordered: true
                Layout.preferredWidth: Style.space(64)
                Accessible.name: modelData.title
                onClicked: root.prefs[modelData.key] = !selected
              }
            }
          }
          Item { Layout.fillHeight: true }
          Action {
            Layout.fillWidth: true
            bordered: true
            text: root.trUi("Restore defaults","بازگشت به پیش‌فرض‌ها")
            onClicked: root.prefs.resetDefaults()
          }
        }
        ColumnLayout {
          visible: !body.zen && !body.settingsOpen
          Layout.preferredWidth: Math.min(Style.space(274),body.width * .3)
          Layout.maximumWidth: Math.min(Style.space(294),body.width * .3)
          Layout.fillHeight: true
          spacing: Style.space(9)
          RowLayout {
            Layout.fillWidth: true
            Action {
              text: body.filterMode===1 ? root.trUi("New prompt","پرامپت جدید") : root.trUi("New","جدید")
              iconText: "+"
              selected: true
              tooltipText: "Ctrl+N"
              enabled: root.store.ready
              onClicked: body.addNote()
            }
            Item { Layout.fillWidth: true }
            Label { text: root.num(body.matches.length); color: root.muted }
            Label { Layout.minimumWidth: 0; color: root.rose; text: "OmaNote"; font.bold: true; font.pixelSize: Style.space(20) }
            SettingsButton {
              id: notebookSettings
              onClicked: body.settingsOpen = true
            }
          }
          Field {
            id: search
            Layout.fillWidth: true
            placeholderText: root.trUi("Search notes…","جست‌وجو در متن و عنوان…")
            leftPadding: Style.space(36)
            background: Rectangle { radius: 8; color: Qt.alpha(root.accent,.11); border.color: search.activeFocus ? root.accent : "transparent" }
            Action {
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              iconText: search.text ? "󰅖" : "󰍉"
              onClicked: { search.clear(); search.forceActiveFocus() }
            }
            onAccepted: if (body.matches.length) {
              root.selectedSlot = body.matches[0]
              body.focusItem.forceActiveFocus()
            }
          }
          RowLayout {
            Layout.fillWidth: true
            layoutDirection: root.fa ? Qt.RightToLeft : Qt.LeftToRight
            spacing: 2
            Repeater {
              model: [root.trUi("All","همه"),root.trUi("Prompts","پرامپت‌ها"),root.trUi("Pinned","سنجاق‌ها")]
              Action {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                horizontalPadding: Style.space(6)
                text: modelData
                selected: body.filterMode === index
                onClicked: body.filterMode = index
              }
            }
            Action {
              iconText: "󰌌"
              horizontalPadding: Style.space(7)
              selected: body.filterMode === 3
              tooltipText: root.trUi("Notes with copy shortcuts","یادداشت‌های دارای میان‌بر کپی")
              Accessible.name: tooltipText
              onClicked: { if (selected) body.filterMode = 0; else body.showShortcuts() }
            }
          }
          ListView {
            id: slots
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: Style.space(5)
            model: body.matches
            currentIndex: body.matches.indexOf(root.selectedSlot)
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: GripBar { id: listGrip; tint: root.rose }
            Label {
              anchors.centerIn: parent
              visible: !slots.count
              text: body.filterMode === 3 && !search.text
                ? root.trUi("No copy shortcuts assigned","هنوز میان‌بری تعیین نشده")
                : root.trUi("No matches","موردی پیدا نشد")
              color: root.muted
            }
            delegate: Button {
              id: noteRow
              onRightClicked: {
                const at = noteRow.mapToItem(body,0,height/2)
                root.selectedSlot = modelData
                body.openMenu(body,at.x,at.y,false)
              }
              required property int modelData
              readonly property color itemTint: meta.tint || root.accent
              accent: itemTint
              color: Qt.alpha(itemTint, selected ? .18 : hot ? .10 : 0)
              radius: Style.space(7)
              readonly property var meta: root.store.info[modelData] || ({})
              readonly property string draft: (root.store.drafts[modelData] || "").trim()
              readonly property int firstBreak: draft.indexOf("\n")
              width: slots.width - (listGrip.visible ? listGrip.width : 0)
              height: Style.space(root.prefs.snippets ? 66 : 45)
              selected: modelData === root.selectedSlot
              onClicked: { root.selectedSlot = modelData; body.focusItem.forceActiveFocus() }
              Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 3; height: parent.height*.6; radius: 2
                color: itemTint; visible: selected || !!meta.tint
              }
              ColumnLayout {
                anchors.fill: parent
                anchors.margins: Style.space(9)
                spacing: 0
                RowLayout {
                  Layout.fillWidth: true
                  Label { text: root.num(modelData+1); color: selected ? root.accent : root.muted; font.pixelSize: Style.space(12) }
                  Label {
                    visible: !!meta.copyKey
                    text: meta.copyKey ? "Super+" + meta.copyKey : ""
                    color: itemTint
                    font.pixelSize: Style.space(12)
                    font.bold: true
                  }
                  Label { font.family: Style.font.family; text: (meta.pinned ? "󰐃 " : "") + (meta.locked ? "󰌾 " : "") + (meta.prompt ? "󰘦" : ""); color: root.accent }
                  Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: (meta.name || !root.prefs.snippets && root.slotTitle(modelData) || draft.split("\n",1)[0] || root.trUi("Untitled","بدون عنوان"))
                    font.bold: true
                    color: selected || meta.tint ? itemTint : root.ink
                  }
                  Label {
                    visible: !!meta.symbol
                    text: meta.symbol || ""
                    Layout.maximumWidth: Style.space(48)
                    font.pixelSize: Style.space(17)
                    color: itemTint
                  }
                }
                Label {
                  Layout.fillWidth: true
                  Layout.minimumWidth: 0
                  visible: root.prefs.snippets
                  text: ((meta.name ? draft : firstBreak >= 0 ? draft.slice(firstBreak+1).trim() : "").slice(0,120).replace(/\s+/g," ") ||
                    (draft ? root.num(draft.length) + root.trUi(" characters"," نویسه") : root.trUi("Empty","خالی")))
                  color: root.muted
                  font.pixelSize: Style.space(13)
                }
              }
            }
          }
        }
      }
    }
  }
}

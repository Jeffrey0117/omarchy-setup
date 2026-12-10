import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root

  property var shell: null
  property var manifest: null
  property bool opened: false

  // Look, read live from ~/.config/omarchy/bigtype.json.
  property var settings: ({})
  function setting(key, fallback) {
    var v = root.settings ? root.settings[key] : undefined
    return typeof v === "number" && isFinite(v) ? v : fallback
  }
  // Text size, and box width as a share of the screen.
  readonly property int fontSize: Style.space(Math.max(12, Math.min(200, setting("fontSize", 52))))
  readonly property real widthShare: Math.max(0.2, Math.min(1, setting("widthShare", 0.7)))
  property real maxHeightShare: 0.6
  // How solid the box is: 0 is fully see-through, 1 is opaque.
  readonly property real backgroundOpacity: Math.max(0, Math.min(1, setting("boxOpacity", 0.3)))
  // How dark everything but the target window gets, and its frame.
  readonly property real dim: Math.max(0, Math.min(1, setting("dim", 0.5)))
  readonly property int frameWidth: Math.max(0, Math.min(20, Math.round(setting("frameWidth", 4))))

  // The input method in use, for the badge and to reopen in the same one.
  readonly property string imCurrent: String((Commons.InputMethodState.state || {}).current || "")
  readonly property bool imLatin: imCurrent === "" || imCurrent.indexOf("keyboard-") === 0
  property bool imSettled: false
  onImCurrentChanged: {
    if (opened && imSettled && imCurrent !== "")
      Quickshell.execDetached(["bash", root.modeScript, "remember", imCurrent])
  }
  Timer { id: imSettle; interval: 700; onTriggered: root.imSettled = true }

  // The window the text will be sent to, in screen coordinates.
  property bool hasTarget: false
  property real tx: 0
  property real ty: 0
  property real tw: 0
  property real th: 0
  property string targetAddress: ""
  property string targetTitle: ""

  // The window's own colour, as its border and its title label show it.
  property string targetTint: ""
  // "sessions" when the text goes to the line of the sessions list (Super + U)
  // and not to a window.
  property string targetInto: ""
  readonly property color tint: /^#[0-9a-fA-F]{6}$/.test(targetTint) ? targetTint : Commons.Color.accent
  readonly property string targetName: root.targetTitle

  FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/bigtype.json"
    watchChanges: true
    onFileChanged: reload()
    onLoaded: {
      try {
        var parsed = JSON.parse(text())
        if (parsed && typeof parsed === "object") root.settings = parsed
      } catch (e) {}
    }
  }

  readonly property string sendScript: Qt.resolvedUrl("send.sh").toString().replace(/^file:\/\//, "")
  readonly property string modeScript: Qt.resolvedUrl("bigtype.sh").toString().replace(/^file:\/\//, "")
  readonly property int pad: Style.space(28)

  // Tell the mode script the box closed, so it listens for typing again.
  onOpenedChanged: if (!opened) Quickshell.execDetached(["bash", root.modeScript, "closed"])

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function open(payloadJson) {
    var target = null
    try { target = JSON.parse(payloadJson || "{}") } catch (e) {}
    root.hasTarget = !!target && target.w > 0 && target.h > 0
    if (root.hasTarget) {
      root.tx = target.x; root.ty = target.y; root.tw = target.w; root.th = target.h
    }
    root.targetAddress = target && target.address ? String(target.address) : ""
    root.targetTitle = target && target.title ? String(target.title).slice(0, 200) : ""
    root.targetTint = target && target.tint ? String(target.tint) : ""
    root.targetInto = target && target.into ? String(target.into) : ""
    root.imSettled = false
    imSettle.restart()
    root.opened = true
    Qt.callLater(function() {
      editor.forceActiveFocus()
      editor.cursorPosition = editor.length
    })
  }

  function close() {
    root.opened = false
  }

  function dismiss() {
    root.opened = false
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "jeffby8.bigtype")
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function send(submit) {
    var text = editor.text
    if (text.trim().length === 0) {
      root.dismiss()
      return
    }
    editor.text = ""
    root.dismiss()
    Quickshell.execDetached(["bash", root.sendScript, text, submit ? "1" : "0", root.targetInto])
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "jeffby8-bigtype"

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    // Everything but the target window goes darker.
    Item {
      id: spotlight
      anchors.fill: parent
      visible: root.hasTarget && root.dim > 0
      readonly property color shade: Qt.rgba(0, 0, 0, root.dim)
      readonly property real edgeL: Math.max(0, Math.min(width, root.tx))
      readonly property real edgeT: Math.max(0, Math.min(height, root.ty))
      readonly property real edgeR: Math.max(edgeL, Math.min(width, root.tx + root.tw))
      readonly property real edgeB: Math.max(edgeT, Math.min(height, root.ty + root.th))

      Rectangle { x: 0; y: 0; width: spotlight.width; height: spotlight.edgeT; color: spotlight.shade }
      Rectangle { x: 0; y: spotlight.edgeB; width: spotlight.width; height: spotlight.height - spotlight.edgeB; color: spotlight.shade }
      Rectangle { x: 0; y: spotlight.edgeT; width: spotlight.edgeL; height: spotlight.edgeB - spotlight.edgeT; color: spotlight.shade }
      Rectangle { x: spotlight.edgeR; y: spotlight.edgeT; width: spotlight.width - spotlight.edgeR; height: spotlight.edgeB - spotlight.edgeT; color: spotlight.shade }

      // The part of the target window under the box, so the big text stays readable.
      Rectangle {
        readonly property real l: Math.max(spotlight.edgeL, card.x)
        readonly property real t: Math.max(spotlight.edgeT, card.y)
        readonly property real r: Math.min(spotlight.edgeR, card.x + card.width)
        readonly property real b: Math.min(spotlight.edgeB, card.y + card.height)
        x: l; y: t; width: Math.max(0, r - l); height: Math.max(0, b - t)
        color: spotlight.shade
      }
    }

    // A frame around the window the text goes to.
    Rectangle {
      visible: root.hasTarget && root.frameWidth > 0
      x: root.tx - root.frameWidth
      y: root.ty - root.frameWidth
      width: root.tw + root.frameWidth * 2
      height: root.th + root.frameWidth * 2
      color: "transparent"
      border.color: root.tint
      border.width: root.frameWidth
      radius: Style.cornerRadius
    }

    BorderSurface {
      id: card
      // Sits over the window it types into, at the middle of the screen's height.
      width: {
        var widest = panel.width - Style.gapsOut * 2
        var wanted = Math.round(panel.width * root.widthShare)
        if (root.hasTarget) wanted = Math.min(wanted, Math.max(root.tw - Style.gapsOut * 2, Style.space(480)))
        return Math.min(widest, wanted)
      }
      x: {
        var middle = root.hasTarget ? root.tx + root.tw / 2 : panel.width / 2
        return Math.round(Math.max(Style.gapsOut, Math.min(panel.width - width - Style.gapsOut, middle - width / 2)))
      }
      height: Math.min(Math.round(panel.height * root.maxHeightShare),
                       editor.contentHeight + hint.implicitHeight + root.pad * 3)
      anchors.verticalCenter: parent.verticalCenter
      radius: Style.cornerRadius
      color: Qt.rgba(Commons.Color.menu.background.r, Commons.Color.menu.background.g, Commons.Color.menu.background.b, root.backgroundOpacity)
      borderSpec: Border.surfaceSpec("menu", "border", root.tint, Math.max(1, Style.space(3)))

      MouseArea { anchors.fill: parent; onClicked: editor.forceActiveFocus() }

      // The box's edge in the target window's colour, over the theme's own border.
      Rectangle {
        anchors.fill: parent
        radius: Style.cornerRadius
        color: "transparent"
        border.color: root.tint
        border.width: Math.max(2, Style.space(3))
      }

      Flickable {
        id: scroller
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: hint.top
        anchors.margins: root.pad
        contentWidth: width
        contentHeight: editor.contentHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        function follow() {
          var r = editor.cursorRectangle
          if (r.y < contentY) contentY = r.y
          else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height
        }

        TextEdit {
          id: editor
          width: scroller.width
          height: Math.max(scroller.height, contentHeight)
          focus: true
          textFormat: TextEdit.PlainText
          wrapMode: TextEdit.Wrap
          color: Commons.Color.menu.text
          selectionColor: Commons.Color.menu.selectedBackground
          selectedTextColor: Commons.Color.menu.selectedText
          font.family: Style.font.menuFamily
          font.pixelSize: root.fontSize
          cursorVisible: activeFocus
          onCursorRectangleChanged: scroller.follow()

          Keys.priority: Keys.BeforeItem
          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
              root.dismiss()
              event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              if (editor.inputMethodComposing) return
              if (event.modifiers & Qt.ShiftModifier) return
              root.send(!(event.modifiers & Qt.ControlModifier))
              event.accepted = true
            }
          }

          Text {
            textFormat: Text.PlainText
            visible: editor.length === 0 && !editor.inputMethodComposing
            text: strings.t("placeholder")
            color: Commons.Color.menu.text
            opacity: 0.4
            font: editor.font
          }
        }
      }

      // The name of the window the text goes to, in that window's colour.
      Rectangle {
        visible: root.targetName !== ""
        anchors.bottom: parent.top
        anchors.bottomMargin: Style.space(8)
        anchors.left: parent.left
        width: Math.min(nameText.implicitWidth + Style.space(36), parent.width * 0.7)
        height: nameText.implicitHeight + Style.space(14)
        radius: Style.cornerRadius
        color: root.tint

        Text {
          id: nameText
          anchors.verticalCenter: parent.verticalCenter
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(18)
          anchors.rightMargin: Style.space(18)
          textFormat: Text.PlainText
          text: "\u2192 " + root.targetName
          color: Commons.Color.background
          font.family: Style.font.menuFamily
          font.pixelSize: Math.round(root.fontSize * 0.4)
          font.bold: true
          elide: Text.ElideRight
        }
      }

      // Which language the keys will type, sitting on the box's top edge.
      Rectangle {
        anchors.bottom: parent.top
        anchors.bottomMargin: Style.space(8)
        anchors.right: parent.right
        width: badgeText.implicitWidth + Style.space(36)
        height: badgeText.implicitHeight + Style.space(14)
        radius: Style.cornerRadius
        color: root.imLatin ? Commons.Color.menu.background : Commons.Color.accent
        border.color: Commons.Color.accent
        border.width: Math.max(1, Style.space(2))

        Text {
          id: badgeText
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: root.imLatin ? strings.t("latin") : strings.t("chinese")
          color: root.imLatin ? Commons.Color.menu.text : Commons.Color.menu.background
          font.family: Style.font.menuFamily
          font.pixelSize: Math.round(root.fontSize * 0.5)
          font.bold: true
        }
      }

      Text {
        id: hint
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.pad
        anchors.bottomMargin: Math.round(root.pad * 0.6)
        text: strings.t("hint")
        color: Commons.Color.menu.text
        opacity: 0.5
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.title
        elide: Text.ElideRight
      }
    }
  }
}

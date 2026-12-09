import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "TabsModel.js" as TabsModel

// The windows on this bar's workspace as a row of tabs: each one's title, the
// focused one at full strength, a click to focus. Hyprland draws no title
// bars and the terminal has no tabs, so this is where a window's name shows.
BarWidget {
  id: root
  moduleName: "jeffby8.window-tabs"

  readonly property int budget: Math.max(12, Number(root.setting("budget", 54)) || 54)

  readonly property var monitor: {
    var window = root.QsWindow.window
    var screen = window ? window.screen : null
    return screen ? Hyprland.monitorFor(screen) : Hyprland.focusedMonitor
  }
  readonly property int workspaceId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1

  readonly property var tabs: {
    var found = []
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i]
      if (!toplevel.workspace || toplevel.workspace.id !== root.workspaceId) continue
      var place = toplevel.lastIpcObject && Array.isArray(toplevel.lastIpcObject.at) ? toplevel.lastIpcObject.at : [0, 0]
      var title = String(toplevel.title || "")
      found.push({
        address: String(toplevel.address || ""),
        title: TabsModel.clean(title) || "—",
        busy: TabsModel.isBusy(title),
        focused: !!toplevel.activated,
        x: Number(place[0]) || 0,
        y: Number(place[1]) || 0
      })
    }
    found.sort(TabsModel.byPlace)
    return found
  }
  readonly property int room: TabsModel.roomFor(tabs.length, budget)

  function focusTab(tab) {
    var address = tab.address.indexOf("0x") === 0 ? tab.address : "0x" + tab.address
    if (!/^0x[0-9a-f]+$/i.test(address)) return
    Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + address + "\" })")
  }

  // Where a window lies is only learned by asking, so ask when one may have
  // come, gone, or moved.
  readonly property var placeEvents: ["openwindow", "closewindow", "movewindowv2", "changefloatingmode", "workspacev2", "fullscreen"]

  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (root.placeEvents.indexOf(name) >= 0) askPlaces.restart()
    }
  }

  Timer { id: askPlaces; interval: 120; onTriggered: Hyprland.refreshToplevels() }

  Component.onCompleted: Hyprland.refreshToplevels()

  visible: tabs.length > 0 && !root.vertical
  implicitWidth: visible ? row.implicitWidth : 0
  implicitHeight: row.implicitHeight

  Row {
    id: row
    anchors.verticalCenter: parent.verticalCenter
    spacing: 0

    Repeater {
      model: root.tabs

      WidgetButton {
        required property var modelData

        bar: root.bar
        text: (modelData.busy ? "● " : "") + TabsModel.fit(modelData.title, root.room - (modelData.busy ? 2 : 0))
        tooltipText: modelData.title
        opacity: modelData.focused ? 1 : 0.5
        horizontalMargin: 7
        fixedHeight: root.barSize
        onPressed: function() { root.focusTab(modelData) }

        Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

        // Marks the focused tab, which strength alone leaves hard to pick out
        // among two.
        Rectangle {
          visible: modelData.focused
          anchors.bottom: parent.bottom
          anchors.bottomMargin: Style.space(3)
          anchors.horizontalCenter: parent.horizontalCenter
          width: parent.width - Style.space(12)
          height: Math.max(1, Style.space(2))
          radius: height / 2
          color: Commons.Color.accent
        }
      }
    }
  }
}

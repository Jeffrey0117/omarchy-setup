import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// How long was worked with Claude Code today, on the bar. A click opens a
// card under it: today's totals, where the time went by project, the last
// seven days, and a button to the full day-by-day record in the browser.
// The numbers come from the dev log (~/.claude/scripts/devlog.js), brought up
// to date every ten minutes and each time the card opens.
BarWidget {
  id: root
  moduleName: "jeffby8.devlog"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property int present: 0
  property int ai: 0
  property int turns: 0
  property int commits: 0
  property var projects: []
  property var week: []
  property bool missing: false
  property bool popupOpen: false

  readonly property string script: Qt.resolvedUrl("today.sh").toString().replace(/^file:\/\//, "")
  readonly property string page: Quickshell.env("HOME") + "/.claude/devlog/index.html"
  readonly property int longest: projects.reduce(function(most, one) { return Math.max(most, one.min) }, 1)
  readonly property int fullest: week.reduce(function(most, one) { return Math.max(most, one.min) }, 1)

  function close() { popupOpen = false }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function span(minutes) {
    return minutes >= 60
      ? strings.t("hours").arg(Math.floor(minutes / 60)).arg(("0" + (minutes % 60)).slice(-2))
      : strings.t("minutes").arg(minutes)
  }
  function count(value) { return Math.max(0, Math.round(Number(value) || 0)) }

  Process {
    id: reader
    command: ["bash", root.script]
    stdout: StdioCollector {
      onStreamFinished: {
        var read = null
        try { read = JSON.parse(text) } catch (error) {}
        if (!read || typeof read !== "object") return
        root.missing = !!read.missing
        root.present = root.count(read.present)
        root.ai = root.count(read.ai)
        root.turns = root.count(read.turns)
        root.commits = root.count(read.commits)
        root.projects = (Array.isArray(read.projects) ? read.projects : []).slice(0, 6).map(function(one) {
          return { name: String(one.name || "").slice(0, 40), min: root.count(one.min), turns: root.count(one.turns) }
        })
        root.week = (Array.isArray(read.week) ? read.week : []).slice(-7).map(function(one) {
          return { date: String(one.date || "").slice(0, 10), min: root.count(one.min) }
        })
      }
    }
  }
  function refresh() { if (!reader.running) reader.running = true }
  Timer { interval: 600000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // nf-md-timer_outline
    text: "\u{F051B} " + root.span(root.present)
    tooltipText: root.popupOpen ? "" : root.missing ? strings.t("missing")
      : strings.t("tooltip").arg(root.span(root.present)).arg(root.span(root.ai))
    onPressed: function(mouseButton) {
      root.popupOpen = !root.popupOpen
      if (root.popupOpen) root.refresh()
    }
  }

  component Words: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }
  component Faint: Words {
    opacity: 0.6
    font.pixelSize: Style.font.caption
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      Words { text: strings.t("card.title"); font.pixelSize: Style.font.subtitle; font.bold: true }
      Words { visible: root.missing; width: parent.width; wrapMode: Text.Wrap; text: strings.t("missing") }

      // Today's four numbers.
      Row {
        visible: !root.missing
        width: parent.width
        Repeater {
          model: [
            { n: root.span(root.present), l: strings.t("card.present") },
            { n: root.span(root.ai), l: strings.t("card.ai") },
            { n: String(root.turns), l: strings.t("card.turns") },
            { n: String(root.commits), l: strings.t("card.commits") }
          ]
          Column {
            required property var modelData
            width: column.width / 4
            Words { text: modelData.n; font.pixelSize: Style.font.subtitle; font.bold: true }
            Faint { text: modelData.l }
          }
        }
      }

      Rectangle { visible: !root.missing; width: parent.width; height: 1; color: Commons.Color.popups.border; opacity: 0.5 }

      // Where today's time went, the longest first.
      Faint { visible: !root.missing; text: strings.t("card.projects") }
      Words { visible: !root.missing && root.projects.length === 0; text: strings.t("card.none"); opacity: 0.6 }
      Repeater {
        model: root.missing ? [] : root.projects
        Item {
          required property var modelData
          width: column.width
          height: Style.font.body + Style.space(10)
          Words {
            id: projectName
            width: Style.space(120)
            elide: Text.ElideRight
            anchors.verticalCenter: parent.verticalCenter
            text: modelData.name
          }
          Rectangle {
            x: projectName.width + Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(Style.space(3), (parent.width - x - Style.space(52)) * modelData.min / root.longest)
            height: Style.space(8)
            radius: Style.space(3)
            color: Commons.Color.accent
          }
          Words {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.span(modelData.min)
            opacity: 0.75
            font.pixelSize: Style.font.caption
          }
        }
      }

      Rectangle { visible: !root.missing; width: parent.width; height: 1; color: Commons.Color.popups.border; opacity: 0.5 }

      // The last seven days, today at the right.
      Faint { visible: !root.missing; text: strings.t("card.week") }
      Row {
        visible: !root.missing
        width: parent.width
        Repeater {
          model: root.week
          Column {
            required property var modelData
            required property int index
            width: column.width / 7
            spacing: Style.space(3)
            Item {
              width: parent.width
              height: Style.space(46)
              Rectangle {
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: Style.space(18)
                height: modelData.min > 0 ? Math.max(Style.space(3), parent.height * modelData.min / root.fullest) : Style.space(2)
                radius: Style.space(3)
                color: Commons.Color.accent
                opacity: modelData.min > 0 ? (index === root.week.length - 1 ? 1 : 0.6) : 0.2
              }
            }
            Faint { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.min > 0 ? root.span(modelData.min) : "–" }
            Faint { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.date.slice(5).replace("-", "/") }
          }
        }
      }

      Button {
        visible: !root.missing
        text: strings.t("card.open")
        bordered: true
        onClicked: { Quickshell.execDetached(["xdg-open", root.page]); root.close() }
      }
    }
  }
}

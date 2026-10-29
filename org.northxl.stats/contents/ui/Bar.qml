import QtQuick
import QtQuick.Layouts

// A labelled horizontal progress bar: "Label .......... 42%".
Item {
    id: bar
    property string label: ""
    property real value: 0                       // 0..100
    property string valueText: Math.round(value) + "%"
    property color accent: "#4ea1ff"
    property color track: "#262a32"
    property color textColor: "#e8ebf0"
    property color labelColor: "#aeb4c0"

    implicitHeight: 40
    Layout.fillWidth: true

    ColumnLayout {
        anchors.fill: parent
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: bar.label
                color: bar.labelColor
                font { family: "DejaVu Sans Mono"; pixelSize: 15 }
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Text {
                text: bar.valueText
                color: bar.textColor
                font { family: "DejaVu Sans Mono"; pixelSize: 15; bold: true }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 9
            radius: 4
            color: bar.track
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, bar.value / 100))
                height: parent.height
                radius: 4
                color: bar.accent
                Behavior on width { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
            }
        }
    }
}

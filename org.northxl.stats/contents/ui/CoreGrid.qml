import QtQuick
import QtQuick.Layouts

// Per-thread load as a row of small vertical bars (conky-style).
Item {
    id: grid
    property var loads: []            // array of 0..100
    property int count: 32
    property color accent: "#4ea1ff"

    Layout.fillWidth: true
    implicitHeight: flow.implicitHeight

    Grid {
        id: flow
        width: parent.width
        columns: 16
        rowSpacing: 5
        // distribute spacing so 16 columns fill the width
        columnSpacing: (width - columns * cellW) / (columns - 1)
        property real cellW: 11

        Repeater {
            model: grid.count
            delegate: Rectangle {
                width: flow.cellW
                height: 38
                radius: 2
                color: "#22252c"
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    radius: 2
                    property real v: (grid.loads[index] || 0) / 100
                    height: Math.max(2, parent.height * Math.max(0, Math.min(1, v)))
                    color: Qt.rgba(
                        grid.accent.r + (1 - grid.accent.r) * v,
                        grid.accent.g * (1 - 0.5 * v),
                        grid.accent.b * (1 - 0.7 * v), 1)
                    Behavior on height { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}

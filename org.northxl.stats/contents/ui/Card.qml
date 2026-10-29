import QtQuick
import QtQuick.Layouts

// A dark rounded card with an accent-tabbed title. Children added to the
// Card become rows of its inner column (default property -> content column).
Rectangle {
    id: card
    property string title: ""
    property color accent: "#4ea1ff"
    default property alias content: body.data

    Layout.fillWidth: true
    radius: 12
    // translucent so the LCD wallpaper shows through; dark enough to keep text legible
    color: Qt.rgba(0.055, 0.06, 0.075, 0.74)
    border.color: Qt.rgba(1, 1, 1, 0.08)
    border.width: 1
    implicitHeight: col.implicitHeight + 2 * 16

    ColumnLayout {
        id: col
        anchors {
            left: parent.left; right: parent.right; top: parent.top
            margins: 16
        }
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 9
            Rectangle { width: 4; height: 17; radius: 2; color: card.accent }
            Text {
                text: card.title
                color: "#e8ebf0"
                font { family: "DejaVu Sans Mono"; pixelSize: 17; bold: true }
                Layout.fillWidth: true
            }
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            spacing: 10
        }
    }
}

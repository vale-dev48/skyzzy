import QtQuick
import QtQuick.Controls

MenuItem {
    id: item
    property string hint

    implicitHeight: 34
    implicitWidth: 244
    leftPadding: 12
    rightPadding: 12
    opacity: enabled ? 1 : 0.35

    contentItem: Item {
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: item.text
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 13
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            text: item.hint
            color: Theme.textMuted
            font.family: Theme.font
            font.pixelSize: 12
        }
    }
    indicator: null
    background: Rectangle {
        radius: Theme.radiusSmall
        color: item.highlighted ? Theme.hover : "transparent"
    }
}

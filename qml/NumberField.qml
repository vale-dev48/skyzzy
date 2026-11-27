import QtQuick
import QtQuick.Controls

Row {
    id: root
    property string label
    property alias text: field.text
    readonly property int value: parseInt(field.text) || 0
    signal edited

    spacing: 12

    Text {
        width: 90
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: Theme.textMuted
        font.family: Theme.font
        font.pixelSize: 13
    }
    TextField {
        id: field
        width: 160
        height: 38
        leftPadding: 14
        color: Theme.text
        selectionColor: Theme.accentStrong
        selectedTextColor: "#ffffff"
        font.family: Theme.font
        validator: IntValidator { bottom: 1; top: 8000 }
        inputMethodHints: Qt.ImhDigitsOnly
        onTextEdited: root.edited()
        background: Rectangle {
            radius: Theme.radiusSmall
            color: Theme.shelfLow
            border.width: field.activeFocus ? 2 : 1
            border.color: field.activeFocus ? Theme.accent : Theme.outline
        }
    }
}

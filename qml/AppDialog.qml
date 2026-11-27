import QtQuick
import QtQuick.Controls

Popup {
    id: dialog
    property string title
    property string acceptText: "OK"
    property string rejectText: "Annulla"
    property string extraText
    default property alias content: body.data

    signal accepted
    signal extra

    function accept() { close(); accepted() }

    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true
    focus: true
    padding: 24
    width: 380

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 }
        NumberAnimation { property: "scale"; from: 0.9; to: 1; duration: 260; easing.type: Easing.OutBack }
    }
    exit: Transition {
        NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 120 }
        NumberAnimation { property: "scale"; from: 1; to: 0.95; duration: 120 }
    }

    background: Rectangle {
        radius: Theme.radiusLarge
        color: Theme.shelf
        border.color: Theme.outline
    }
    Overlay.modal: Rectangle { color: "#a0000000" }

    contentItem: Column {
        spacing: 18
        Text {
            text: dialog.title
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: 20
        }
        Column {
            id: body
            width: parent.width
            spacing: 12
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Chip {
                visible: dialog.extraText.length > 0
                text: dialog.extraText
                implicitHeight: 38
                onClicked: { dialog.close(); dialog.extra() }
            }
            Chip {
                visible: dialog.rejectText.length > 0
                text: dialog.rejectText
                implicitHeight: 38
                restColor: Theme.shelfLow
                onClicked: dialog.close()
            }
            Chip {
                text: dialog.acceptText
                implicitHeight: 38
                checked: true
                onClicked: dialog.accept()
            }
        }
    }
}

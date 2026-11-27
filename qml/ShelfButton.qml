import QtQuick
import QtQuick.Controls

// "Icona app" della shelf: cerchio bianco che diventa quadrato arrotondato se attivo.
AbstractButton {
    id: control
    property string iconName
    property color tint: Theme.blue
    property string tip

    implicitWidth: 42
    implicitHeight: 48
    focusPolicy: Qt.NoFocus
    hoverEnabled: true

    ToolTip.visible: hovered && tip.length > 0
    ToolTip.delay: 500
    ToolTip.text: tip

    contentItem: Item {
        Rectangle {
            id: disc
            width: 38
            height: 38
            anchors.horizontalCenter: parent.horizontalCenter
            y: 2
            radius: control.checked ? 12 : 19
            color: control.checked ? control.tint : (control.hovered ? "#e3e9f4" : "#ffffff")
            scale: control.down ? 0.9 : 1

            Behavior on radius { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 90 } }

            Icon {
                anchors.centerIn: parent
                name: control.iconName
                color: control.checked ? "#ffffff" : control.tint
            }
        }
        // Indicatore "app aperta".
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: control.checked ? 14 : 4
            height: 4
            radius: 2
            color: Theme.accent
            opacity: control.checked ? 1 : 0
            Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }
    }
}

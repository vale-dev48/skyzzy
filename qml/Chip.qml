import QtQuick
import QtQuick.Controls

// Pulsante a pillola: solo icona, solo testo, o entrambi.
AbstractButton {
    id: control
    property string iconName
    property string tip
    property color restColor: "transparent"
    property color foreground: Theme.text

    implicitHeight: 32
    implicitWidth: Math.max(implicitHeight, contentRow.implicitWidth + (text ? 24 : 0))
    focusPolicy: Qt.NoFocus
    hoverEnabled: true
    opacity: enabled ? 1 : 0.35
    scale: down ? 0.9 : 1
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
    Behavior on opacity { NumberAnimation { duration: 180 } }

    ToolTip.visible: hovered && tip.length > 0
    ToolTip.delay: 500
    ToolTip.text: tip

    background: Rectangle {
        radius: control.checked ? 10 : height / 2
        color: control.checked ? Theme.accent
                               : control.down ? Theme.outline
                                              : control.hovered ? Theme.hover : control.restColor
        Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 100 } }
    }

    contentItem: Item {
        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 6
            Icon {
                visible: control.iconName.length > 0
                anchors.verticalCenter: parent.verticalCenter
                name: control.iconName
                size: 18
                color: control.checked ? Theme.accentText : control.foreground
            }
            Text {
                visible: control.text.length > 0
                anchors.verticalCenter: parent.verticalCenter
                text: control.text
                color: control.checked ? Theme.accentText : control.foreground
                font.family: Theme.font
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
    }
}

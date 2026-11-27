import QtQuick
import QtQuick.Controls

// Selettore HSV + esadecimale.
AppDialog {
    id: picker
    property real hue: 0
    property real saturation: 1
    property real value: 1
    readonly property color current: Qt.hsva(hue, saturation, value, 1)

    signal chosen(color result)

    function openWith(start) {
        hue = Math.max(0, start.hsvHue)
        saturation = start.hsvSaturation
        value = start.hsvValue
        open()
    }

    title: "Colore personalizzato"
    width: 340
    onAccepted: chosen(current)

    Rectangle {
        id: field
        width: parent.width
        height: 180
        radius: Theme.radius
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#ffffff" }
            GradientStop { position: 1; color: Qt.hsva(picker.hue, 1, 1, 1) }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: "#000000" }
            }
        }
        Rectangle {
            x: picker.saturation * parent.width - width / 2
            y: (1 - picker.value) * parent.height - height / 2
            width: 18
            height: 18
            radius: 9
            color: picker.current
            border.color: "#ffffff"
            border.width: 3
        }
        MouseArea {
            anchors.fill: parent
            preventStealing: true
            function pick(mouse) {
                picker.saturation = Math.max(0, Math.min(1, mouse.x / width))
                picker.value = 1 - Math.max(0, Math.min(1, mouse.y / height))
            }
            onPressed: mouse => pick(mouse)
            onPositionChanged: mouse => pick(mouse)
        }
    }

    Rectangle {
        width: parent.width
        height: 20
        radius: 10
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.000; color: "#ff0000" }
            GradientStop { position: 0.167; color: "#ffff00" }
            GradientStop { position: 0.333; color: "#00ff00" }
            GradientStop { position: 0.500; color: "#00ffff" }
            GradientStop { position: 0.667; color: "#0000ff" }
            GradientStop { position: 0.833; color: "#ff00ff" }
            GradientStop { position: 1.000; color: "#ff0000" }
        }
        Rectangle {
            x: picker.hue * (parent.width - width)
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            radius: 10
            color: Qt.hsva(picker.hue, 1, 1, 1)
            border.color: "#ffffff"
            border.width: 3
        }
        MouseArea {
            anchors.fill: parent
            preventStealing: true
            function pick(mouse) { picker.hue = Math.max(0, Math.min(0.999, mouse.x / width)) }
            onPressed: mouse => pick(mouse)
            onPositionChanged: mouse => pick(mouse)
        }
    }

    Row {
        spacing: 12
        Rectangle {
            width: 38
            height: 38
            radius: 19
            color: picker.current
            border.color: Theme.outline
        }
        TextField {
            id: hex
            width: 120
            height: 38
            leftPadding: 14
            color: Theme.text
            font.family: Theme.font
            maximumLength: 7
            background: Rectangle {
                radius: Theme.radiusSmall
                color: Theme.shelfLow
                border.color: hex.activeFocus ? Theme.accent : Theme.outline
            }
            Binding on text {
                when: !hex.activeFocus
                value: picker.current.toString()
            }
            onTextEdited: {
                if (!/^#?[0-9a-fA-F]{6}$/.test(text))
                    return
                const c = Qt.color(text.startsWith("#") ? text : "#" + text)
                picker.hue = Math.max(0, c.hsvHue)
                picker.saturation = c.hsvSaturation
                picker.value = c.hsvValue
            }
        }
    }
}

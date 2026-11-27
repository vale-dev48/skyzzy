import QtQuick
import QtQuick.Controls

Menu {
    id: menu
    padding: 8
    implicitWidth: 260
    delegate: AppMenuItem {}

    enter: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 }
        NumberAnimation { property: "scale"; from: 0.92; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }
    exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 100 } }

    background: Rectangle {
        implicitWidth: 260
        radius: Theme.radius
        color: Theme.shelf
        border.color: Theme.outline
    }
}

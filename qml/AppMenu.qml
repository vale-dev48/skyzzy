import QtQuick
import QtQuick.Controls

Menu {
    id: menu
    padding: 8
    implicitWidth: 260
    delegate: AppMenuItem {}

    background: Rectangle {
        implicitWidth: 260
        radius: Theme.radius
        color: Theme.shelf
        border.color: Theme.outline
    }
}

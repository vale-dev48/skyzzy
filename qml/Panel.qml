import QtQuick

// Pannello flottante che si adatta al contenuto.
Rectangle {
    default property alias content: row.data
    property int padding: 6

    implicitWidth: row.implicitWidth + padding * 2 + 4
    implicitHeight: 44
    radius: height / 2
    color: Theme.shelf
    clip: true
    Behavior on implicitWidth { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

    // Blocca i clic verso il foglio sottostante.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: w => w.accepted = true }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 2
    }
}

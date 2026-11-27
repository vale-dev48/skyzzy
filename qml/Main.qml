import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Shapes
import QtQuick.Window
import Skyzzy

ApplicationWindow {
    id: window
    width: 1280
    height: 800
    minimumWidth: 1120
    minimumHeight: 640
    visible: true
    flags: Qt.Window | Qt.FramelessWindowHint
    color: Theme.background
    title: (canvas.modified ? "• " : "") + canvas.fileName + " - Skyzzy"
    font.family: Theme.font

    palette.toolTipBase: Theme.shelf
    palette.toolTipText: Theme.text

    readonly property bool maximized: visibility === Window.Maximized
    readonly property var zoomSteps: [0.125, 0.25, 0.5, 0.75, 1, 1.5, 2, 3, 4, 6, 8, 12, 16]
    readonly property bool editingText: textBox.visible
    readonly property bool busy: editingText || newDialog.visible || sizeDialog.visible
                                 || confirmDialog.visible || colorDialog.visible
    property bool forceClose: false
    property var pendingAction: null
    property int textSize: 32
    property bool textBold: false
    property bool textItalic: false

    // ---- Azioni --------------------------------------------------------------

    function flushText() { textBox.commit() }

    function run(action) { flushText(); action() }

    // Chiede conferma se ci sono modifiche non salvate.
    function guard(action) {
        flushText()
        if (!canvas.modified) {
            action()
            return
        }
        pendingAction = action
        confirmDialog.open()
    }

    function save(then) {
        flushText()
        if (canvas.fileUrl.toString().length === 0) {
            saveAs(then)
            return
        }
        if (canvas.save(canvas.fileUrl) && then)
            then()
    }

    function saveAs(then) {
        flushText()
        saveDialog.then = then ?? null
        saveDialog.open()
    }

    function openFile(url) {
        if (canvas.load(url))
            Qt.callLater(fit)
    }

    function setZoom(value) {
        flushText()
        canvas.zoom = Math.max(zoomSteps[0], Math.min(zoomSteps[zoomSteps.length - 1], value))
    }

    function zoomStep(direction) {
        const z = canvas.zoom
        const next = direction > 0 ? zoomSteps.find(s => s > z + 0.001)
                                   : zoomSteps.slice().reverse().find(s => s < z - 0.001)
        if (next !== undefined)
            setZoom(next)
    }

    function fit() {
        setZoom(Math.min(1, (flick.width - 64) / canvas.imageSize.width,
                         (flick.height - 150) / canvas.imageSize.height))
        flick.contentX = 0
        flick.contentY = 0
    }

    Component.onCompleted: Qt.callLater(fit)

    onClosing: close => {
        flushText()
        if (canvas.modified && !forceClose) {
            close.accepted = false
            guard(() => { forceClose = true; window.close() })
        }
    }

    // ---- Scorciatoie ---------------------------------------------------------

    component Key: Shortcut { enabled: !window.busy }

    Key { sequences: [StandardKey.New]; onActivated: window.guard(() => newDialog.openFresh()) }
    Key { sequences: [StandardKey.Open]; onActivated: window.guard(() => openDialog.open()) }
    Key { sequence: "Ctrl+S"; onActivated: window.save() }
    Key { sequence: "Ctrl+Shift+S"; onActivated: window.saveAs() }
    Key { sequence: "Ctrl+Z"; onActivated: canvas.undo() }
    Key { sequences: ["Ctrl+Y", "Ctrl+Shift+Z"]; onActivated: canvas.redo() }
    Key { sequence: "Ctrl+A"; onActivated: canvas.selectAll() }
    Key { sequence: "Ctrl+C"; onActivated: canvas.copy() }
    Key { sequence: "Ctrl+X"; onActivated: canvas.cut() }
    Key { sequence: "Ctrl+V"; onActivated: canvas.paste() }
    Key { sequence: "Delete"; onActivated: canvas.deleteSelection() }
    Key { sequence: "Escape"; onActivated: canvas.deselect() }
    Key { sequence: "Ctrl+Shift+X"; onActivated: canvas.crop() }
    Key { sequences: ["Ctrl++", "Ctrl+="]; onActivated: window.zoomStep(1) }
    Key { sequence: "Ctrl+-"; onActivated: window.zoomStep(-1) }
    Key { sequence: "Ctrl+0"; onActivated: window.setZoom(1) }
    Key { sequence: "X"; onActivated: canvas.swapColors() }
    Key { sequence: "["; onActivated: canvas.strokeSize = Math.max(1, canvas.strokeSize - 1) }
    Key { sequence: "]"; onActivated: canvas.strokeSize = Math.min(80, canvas.strokeSize + 1) }

    Repeater {
        model: toolModel
        Item {
            required property string tool
            required property string shortcut
            Shortcut {
                enabled: !window.busy
                sequence: parent.shortcut
                onActivated: canvas.tool = parent.tool
            }
        }
    }

    ListModel {
        id: toolModel
        ListElement { tool: "select"; tip: "Seleziona (S)"; shortcut: "S"; tint: "#1a73e8" }
        ListElement { tool: "pencil"; tip: "Matita (P)"; shortcut: "P"; tint: "#e8710a" }
        ListElement { tool: "brush"; tip: "Pennello (B)"; shortcut: "B"; tint: "#1a73e8" }
        ListElement { tool: "fill"; tip: "Riempi (F)"; shortcut: "F"; tint: "#1e8e3e" }
        ListElement { tool: "text"; tip: "Testo (T)"; shortcut: "T"; tint: "#5f6368" }
        ListElement { tool: "eraser"; tip: "Gomma (E)"; shortcut: "E"; tint: "#d93025" }
        ListElement { tool: "picker"; tip: "Contagocce (I)"; shortcut: "I"; tint: "#00897b" }
        ListElement { tool: "shape"; tip: "Forme (U)"; shortcut: "U"; tint: "#f29900" }
        ListElement { tool: "zoom"; tip: "Lente (Z)"; shortcut: "Z"; tint: "#5f6368" }
    }

    // ---- Barra di stato in alto ---------------------------------------------

    Item {
        id: topBar
        width: parent.width
        height: 40

        DragHandler {
            target: null
            onActiveChanged: if (active) window.startSystemMove()
        }
        TapHandler {
            onDoubleTapped: window.maximized ? window.showNormal() : window.showMaximized()
        }

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                source: "qrc:/assets/logo.png"
                sourceSize: Qt.size(44, 44)
                mipmap: true
            }
            Item { width: 4; height: 1 }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: 12
                width: Math.min(implicitWidth, 320)
                elide: Text.ElideMiddle
                text: canvas.fileName + (canvas.modified ? "  •" : "")
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            component MenuChip: Chip {
                property Menu menu
                implicitHeight: 28
                onClicked: { window.flushText(); menu.popup(this, 0, height + 6) }
            }

            MenuChip { text: "File"; menu: fileMenu }
            MenuChip { text: "Modifica"; menu: editMenu }
            MenuChip { text: "Immagine"; menu: imageMenu }
            MenuChip { text: "Visualizza"; menu: viewMenu }
        }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Chip { iconName: "minimize"; implicitHeight: 28; onClicked: window.showMinimized() }
            Chip {
                iconName: "maximize"
                implicitHeight: 28
                onClicked: window.maximized ? window.showNormal() : window.showMaximized()
            }
            Chip { iconName: "close"; implicitHeight: 28; onClicked: window.close() }
        }
    }

    AppMenu {
        id: fileMenu
        AppMenuItem { text: "Nuovo…"; hint: "Ctrl+N"; onTriggered: window.guard(() => newDialog.openFresh()) }
        AppMenuItem { text: "Apri…"; hint: "Ctrl+O"; onTriggered: window.guard(() => openDialog.open()) }
        AppMenuItem { text: "Salva"; hint: "Ctrl+S"; onTriggered: window.save() }
        AppMenuItem { text: "Salva con nome…"; hint: "Ctrl+Shift+S"; onTriggered: window.saveAs() }
        AppMenuItem { text: "Esci"; hint: "Alt+F4"; onTriggered: window.close() }
    }
    AppMenu {
        id: editMenu
        AppMenuItem { text: "Annulla"; hint: "Ctrl+Z"; enabled: canvas.canUndo; onTriggered: canvas.undo() }
        AppMenuItem { text: "Ripeti"; hint: "Ctrl+Y"; enabled: canvas.canRedo; onTriggered: canvas.redo() }
        AppMenuItem { text: "Taglia"; hint: "Ctrl+X"; enabled: canvas.hasSelection; onTriggered: canvas.cut() }
        AppMenuItem { text: "Copia"; hint: "Ctrl+C"; onTriggered: canvas.copy() }
        AppMenuItem { text: "Incolla"; hint: "Ctrl+V"; onTriggered: canvas.paste() }
        AppMenuItem { text: "Seleziona tutto"; hint: "Ctrl+A"; onTriggered: canvas.selectAll() }
        AppMenuItem { text: "Elimina selezione"; hint: "Canc"; enabled: canvas.hasSelection; onTriggered: canvas.deleteSelection() }
    }
    AppMenu {
        id: imageMenu
        AppMenuItem { text: "Ridimensiona…"; onTriggered: sizeDialog.openFor(true) }
        AppMenuItem { text: "Dimensioni foglio…"; onTriggered: sizeDialog.openFor(false) }
        AppMenuItem { text: "Ritaglia sulla selezione"; hint: "Ctrl+Shift+X"; enabled: canvas.hasSelection; onTriggered: canvas.crop() }
        AppMenuItem { text: "Ruota a destra"; onTriggered: canvas.rotate(90) }
        AppMenuItem { text: "Ruota a sinistra"; onTriggered: canvas.rotate(-90) }
        AppMenuItem { text: "Rifletti in orizzontale"; onTriggered: canvas.flip(true) }
        AppMenuItem { text: "Rifletti in verticale"; onTriggered: canvas.flip(false) }
        AppMenuItem { text: "Inverti colori"; onTriggered: canvas.invertColors() }
        AppMenuItem { text: "Cancella tutto"; onTriggered: canvas.clearImage() }
    }
    AppMenu {
        id: viewMenu
        AppMenuItem { text: "Ingrandisci"; hint: "Ctrl++"; onTriggered: window.zoomStep(1) }
        AppMenuItem { text: "Riduci"; hint: "Ctrl+-"; onTriggered: window.zoomStep(-1) }
        AppMenuItem { text: "Dimensioni reali"; hint: "Ctrl+0"; onTriggered: window.setZoom(1) }
        AppMenuItem { text: "Adatta alla finestra"; onTriggered: window.fit() }
    }

    // ---- Area di lavoro ------------------------------------------------------

    Rectangle {
        id: workspace
        anchors.top: topBar.bottom
        anchors.bottom: shelf.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        anchors.bottomMargin: 8
        radius: Theme.radiusLarge
        color: Theme.surface
        clip: true

        Flickable {
            id: flick
            anchors.fill: parent
            anchors.margins: 8
            clip: true
            interactive: false
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: Math.max(width, canvas.width + 64)
            contentHeight: Math.max(height, canvas.height + 150)

            ScrollBar.vertical: ScrollBar { policy: flick.contentHeight > flick.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }
            ScrollBar.horizontal: ScrollBar { policy: flick.contentWidth > flick.width ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff }

            Item {
                id: sheet
                x: Math.round((flick.contentWidth - width) / 2)
                // Un po' più in alto del centro: sotto c'è la barra opzioni.
                y: Math.max(32, Math.round((flick.contentHeight - height - 60) / 2))
                width: canvas.width
                height: canvas.height

                // Ombra morbida del foglio.
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.fill: parent
                        anchors.margins: -(index + 1) * 2
                        anchors.topMargin: -(index + 1) * 2 + 3
                        radius: (index + 1) * 2
                        color: "#18000000"
                    }
                }

                CanvasItem {
                    id: canvas
                    objectName: "canvas"
                    width: Math.round(imageSize.width * zoom)
                    height: Math.round(imageSize.height * zoom)

                    onTextRequested: (x, y) => {
                        if (textBox.visible)
                            textBox.commit()
                        else
                            textBox.start(x, y)
                    }
                    onZoomRequested: direction => window.zoomStep(direction)
                    onToolChanged: window.flushText()
                    onErrorOccurred: message => { errorDialog.message = message; errorDialog.open() }

                    HoverHandler {
                        cursorShape: canvas.tool === "text" ? Qt.IBeamCursor
                                   : canvas.tool === "select" ? Qt.CrossCursor
                                   : canvas.tool === "zoom" ? Qt.PointingHandCursor : Qt.CrossCursor
                    }
                }

                // Contorno della selezione.
                Shape {
                    visible: canvas.hasSelection
                    x: canvas.selectionRect.x * canvas.zoom
                    y: canvas.selectionRect.y * canvas.zoom
                    width: canvas.selectionRect.width * canvas.zoom
                    height: canvas.selectionRect.height * canvas.zoom

                    component Ants: ShapePath {
                        property Item box
                        fillColor: "transparent"
                        strokeWidth: 1.5
                        startX: 0; startY: 0
                        PathLine { x: box.width; y: 0 }
                        PathLine { x: box.width; y: box.height }
                        PathLine { x: 0; y: box.height }
                        PathLine { x: 0; y: 0 }
                    }
                    id: ants
                    Ants { box: ants; strokeColor: "#ffffff" }
                    Ants {
                        box: ants
                        strokeColor: Theme.accentStrong
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [4, 4]
                        NumberAnimation on dashOffset {
                            from: 8; to: 0; duration: 600
                            loops: Animation.Infinite
                            running: canvas.hasSelection
                        }
                    }
                }

                // Casella di testo, prima di fissarlo sul foglio.
                Rectangle {
                    id: textBox
                    property real imageX: 0
                    property real imageY: 0
                    readonly property real imageWidth: Math.max(40, Math.min(560, canvas.imageSize.width - imageX))

                    function start(px, py) {
                        imageX = Math.round(px)
                        imageY = Math.round(py)
                        editor.text = ""
                        visible = true
                        editor.forceActiveFocus()
                    }
                    function commit() {
                        if (!visible)
                            return
                        visible = false
                        canvas.commitText(imageX, imageY, imageWidth, editor.text,
                                          Qt.font({ family: Theme.font, pixelSize: window.textSize,
                                                    bold: window.textBold, italic: window.textItalic }))
                    }

                    visible: false
                    x: imageX * canvas.zoom
                    y: imageY * canvas.zoom
                    width: imageWidth * canvas.zoom
                    height: Math.max(editor.contentHeight, window.textSize * 1.4) * canvas.zoom
                    color: "transparent"
                    border.color: Theme.accentStrong

                    TextEdit {
                        id: editor
                        width: textBox.imageWidth
                        scale: canvas.zoom
                        transformOrigin: Item.TopLeft
                        textFormat: TextEdit.PlainText
                        wrapMode: TextEdit.Wrap
                        color: canvas.primaryColor
                        selectionColor: Theme.accentStrong
                        font.family: Theme.font
                        font.pixelSize: window.textSize
                        font.bold: window.textBold
                        font.italic: window.textItalic
                        Keys.onEscapePressed: textBox.visible = false
                        Keys.onPressed: event => {
                            if ((event.modifiers & Qt.ControlModifier)
                                    && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                                textBox.commit()
                                event.accepted = true
                            }
                        }
                    }
                }

                // Maniglie per cambiare le dimensioni del foglio.
                Rectangle {
                    id: resizePreview
                    property int newWidth: canvas.imageSize.width
                    property int newHeight: canvas.imageSize.height
                    visible: false
                    width: newWidth * canvas.zoom
                    height: newHeight * canvas.zoom
                    color: "transparent"
                    border.color: Theme.accent
                    border.width: 2
                }

                component Handle: Rectangle {
                    id: handle
                    property bool horizontal: false
                    property bool vertical: false

                    width: 14
                    height: 14
                    radius: 7
                    color: "#ffffff"
                    border.color: Theme.accentStrong
                    border.width: 3

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -5
                        preventStealing: true
                        cursorShape: handle.horizontal && handle.vertical ? Qt.SizeFDiagCursor
                                   : handle.horizontal ? Qt.SizeHorCursor : Qt.SizeVerCursor
                        onPressed: {
                            window.flushText()
                            resizePreview.newWidth = canvas.imageSize.width
                            resizePreview.newHeight = canvas.imageSize.height
                            resizePreview.visible = true
                        }
                        onPositionChanged: mouse => {
                            const p = mapToItem(sheet, mouse.x, mouse.y)
                            if (handle.horizontal)
                                resizePreview.newWidth = Math.max(1, Math.min(8000, Math.round(p.x / canvas.zoom)))
                            if (handle.vertical)
                                resizePreview.newHeight = Math.max(1, Math.min(8000, Math.round(p.y / canvas.zoom)))
                        }
                        onReleased: {
                            resizePreview.visible = false
                            canvas.resizeCanvas(resizePreview.newWidth, resizePreview.newHeight)
                        }
                        onCanceled: resizePreview.visible = false
                    }
                }

                Handle { horizontal: true; x: parent.width + 4; y: parent.height / 2 - 7 }
                Handle { vertical: true; x: parent.width / 2 - 7; y: parent.height + 4 }
                Handle { horizontal: true; vertical: true; x: parent.width + 4; y: parent.height + 4 }
            }
        }

        // Rotella: scorre; con Ctrl ingrandisce.
        MouseArea {
            anchors.fill: flick
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                if (wheel.modifiers & Qt.ControlModifier) {
                    window.zoomStep(wheel.angleDelta.y > 0 ? 1 : -1)
                    return
                }
                const shift = wheel.modifiers & Qt.ShiftModifier
                const dx = shift ? wheel.angleDelta.y : wheel.angleDelta.x
                const dy = shift ? 0 : wheel.angleDelta.y
                flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, flick.contentX - dx / 2))
                flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY - dy / 2))
            }
        }

        // ---- Pannelli flottanti ----------------------------------------------

        // Posizione e dimensioni.
        Panel {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 12
            padding: 14

            Text {
                height: 32
                verticalAlignment: Text.AlignVCenter
                text: (canvas.cursorInside ? canvas.cursorPosition.x + ", " + canvas.cursorPosition.y + "   " : "")
                      + (canvas.hasSelection ? canvas.selectionRect.width + " × " + canvas.selectionRect.height
                                             : canvas.imageSize.width + " × " + canvas.imageSize.height)
                color: Theme.textMuted
                font.family: Theme.font
                font.pixelSize: 12
            }
        }

        // Zoom.
        Panel {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 12

            Chip { iconName: "minus"; tip: "Riduci"; onClicked: window.zoomStep(-1) }
            Chip { text: Math.round(canvas.zoom * 100) + "%"; width: 60; tip: "100%"; onClicked: window.setZoom(1) }
            Chip { iconName: "plus"; tip: "Ingrandisci"; onClicked: window.zoomStep(1) }
            Chip { iconName: "fit"; tip: "Adatta"; onClicked: window.fit() }
        }

        // Opzioni dello strumento attivo.
        Panel {
            id: options
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            visible: canvas.tool !== "fill" && canvas.tool !== "picker" && canvas.tool !== "zoom"

            // Entrata morbida quando cambia strumento.
            transform: Translate { id: optionsSlide }
            ParallelAnimation {
                id: optionsEnter
                NumberAnimation { target: options; property: "opacity"; from: 0; to: 1; duration: 200 }
                NumberAnimation { target: optionsSlide; property: "y"; from: 12; to: 0; duration: 260; easing.type: Easing.OutBack }
            }
            Connections {
                target: canvas
                function onToolChanged() { optionsEnter.restart() }
            }

            component Divider: Rectangle {
                width: 13
                height: 32
                color: "transparent"
                Rectangle { anchors.centerIn: parent; width: 1; height: 18; color: Theme.outline }
            }

            Repeater {
                model: canvas.tool === "brush" ? [
                    { key: "round", tip: "Pennello tondo" },
                    { key: "calligraphy", tip: "Calligrafico" },
                    { key: "marker", tip: "Pennarello" },
                    { key: "highlighter", tip: "Evidenziatore" },
                    { key: "spray", tip: "Spray" }] : []
                Chip {
                    required property var modelData
                    iconName: modelData.key
                    tip: modelData.tip
                    checked: canvas.brush === modelData.key
                    onClicked: canvas.brush = modelData.key
                }
            }

            Repeater {
                model: canvas.tool === "shape" ? ["line", "rect", "roundrect", "ellipse", "triangle",
                    "righttriangle", "diamond", "pentagon", "hexagon", "arrow", "star", "heart"] : []
                Chip {
                    required property string modelData
                    implicitWidth: 30
                    iconName: modelData
                    checked: canvas.shape === modelData
                    onClicked: canvas.shape = modelData
                }
            }
            Divider { visible: canvas.tool === "shape" }
            Repeater {
                model: canvas.tool === "shape" ? [
                    { key: "outline", icon: "outline", tip: "Solo contorno" },
                    { key: "fill", icon: "filled", tip: "Solo riempimento" },
                    { key: "both", icon: "both", tip: "Contorno e riempimento (colore 2)" }] : []
                Chip {
                    required property var modelData
                    implicitWidth: 30
                    iconName: modelData.icon
                    tip: modelData.tip
                    checked: canvas.fillMode === modelData.key
                    onClicked: canvas.fillMode = modelData.key
                }
            }

            Divider { visible: canvas.tool === "brush" || canvas.tool === "shape" }

            // Spessore.
            Slider {
                id: sizeSlider
                visible: ["pencil", "brush", "eraser", "shape"].indexOf(canvas.tool) >= 0
                width: 130
                height: 32
                from: 1
                to: 80
                stepSize: 1
                focusPolicy: Qt.NoFocus
                value: canvas.strokeSize
                onMoved: canvas.strokeSize = value
                background: Rectangle {
                    x: sizeSlider.leftPadding
                    anchors.verticalCenter: parent.verticalCenter
                    width: sizeSlider.availableWidth
                    height: 10
                    radius: 5
                    color: Theme.shelfLow
                    Rectangle {
                        width: sizeSlider.visualPosition * parent.width
                        height: parent.height
                        radius: 5
                        color: Theme.accent
                    }
                }
                handle: Rectangle {
                    x: sizeSlider.leftPadding + sizeSlider.visualPosition * (sizeSlider.availableWidth - width)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 24
                    radius: 3
                    color: Theme.text
                }
            }
            Text {
                visible: sizeSlider.visible
                width: 46
                height: 32
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: canvas.strokeSize + " px"
                color: Theme.textMuted
                font.family: Theme.font
                font.pixelSize: 12
            }

            // Testo.
            Chip { visible: canvas.tool === "text"; iconName: "minus"; tip: "Corpo più piccolo"; onClicked: window.textSize = Math.max(8, window.textSize - 4) }
            Text {
                visible: canvas.tool === "text"
                width: 46
                height: 32
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: window.textSize + " px"
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 12
            }
            Chip { visible: canvas.tool === "text"; iconName: "plus"; tip: "Corpo più grande"; onClicked: window.textSize = Math.min(200, window.textSize + 4) }
            Chip { visible: canvas.tool === "text"; iconName: "bold"; tip: "Grassetto"; checked: window.textBold; onClicked: window.textBold = !window.textBold }
            Chip { visible: canvas.tool === "text"; iconName: "italic"; tip: "Corsivo"; checked: window.textItalic; onClicked: window.textItalic = !window.textItalic }
            Chip { visible: window.editingText; iconName: "check"; text: "Fatto"; onClicked: textBox.commit() }

            // Selezione.
            Chip { visible: canvas.tool === "select"; text: "Tutto"; onClicked: canvas.selectAll() }
            Chip { visible: canvas.tool === "select"; iconName: "copy"; tip: "Copia"; enabled: canvas.hasSelection; onClicked: canvas.copy() }
            Chip { visible: canvas.tool === "select"; iconName: "cut"; tip: "Taglia"; enabled: canvas.hasSelection; onClicked: canvas.cut() }
            Chip { visible: canvas.tool === "select"; text: "Incolla"; onClicked: canvas.paste() }
            Chip { visible: canvas.tool === "select"; iconName: "crop"; tip: "Ritaglia"; enabled: canvas.hasSelection; onClicked: canvas.crop() }
            Chip { visible: canvas.tool === "select"; iconName: "trash"; tip: "Elimina"; enabled: canvas.hasSelection; onClicked: canvas.deleteSelection() }
        }
    }

    // ---- Shelf ---------------------------------------------------------------

    Rectangle {
        id: shelf
        anchors.bottom: parent.bottom
        width: parent.width
        height: 68
        color: Theme.shelf
        topLeftRadius: Theme.radius
        topRightRadius: Theme.radius

        // Colori.
        Row {
            anchors.left: parent.left
            anchors.leftMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            Item {
                width: 48
                height: 44
                anchors.verticalCenter: parent.verticalCenter

                component Well: Rectangle {
                    property string tip
                    signal activated
                    width: 30
                    height: 30
                    radius: 15
                    border.width: 3
                    border.color: "#ffffff"
                    scale: wellArea.pressed ? 0.9 : 1
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: 220 } }
                    MouseArea {
                        id: wellArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: parent.activated()
                    }
                    ToolTip.visible: wellArea.containsMouse
                    ToolTip.delay: 500
                    ToolTip.text: tip
                }

                Well {
                    x: 18
                    y: 14
                    color: canvas.secondaryColor
                    border.color: Theme.textMuted
                    tip: "Colore 2 (clic destro): modifica"
                    onActivated: colorDialog.edit(false)
                }
                Well {
                    width: 34
                    height: 34
                    radius: 17
                    color: canvas.primaryColor
                    tip: "Colore 1: modifica"
                    onActivated: colorDialog.edit(true)
                }
            }

            Grid {
                anchors.verticalCenter: parent.verticalCenter
                columns: 10
                spacing: 3

                Repeater {
                    model: ["#000000", "#5f6368", "#8b0000", "#e53935", "#fb8c00", "#fdd835", "#2e7d32", "#039be5", "#1e40af", "#6d4c41",
                            "#ffffff", "#bdc1c6", "#f48fb1", "#ff8a80", "#ffcc80", "#fff59d", "#a5d66a", "#81d4fa", "#00897b", "#d7b899"]
                    Rectangle {
                        required property string modelData
                        width: 18
                        height: 18
                        radius: swatchArea.containsMouse ? 5 : 9
                        color: modelData
                        border.color: "#40ffffff"
                        scale: swatchArea.pressed ? 0.8 : swatchArea.containsMouse ? 1.18 : 1
                        Behavior on radius { NumberAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                        MouseArea {
                            id: swatchArea
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    canvas.secondaryColor = parent.modelData
                                else
                                    canvas.primaryColor = parent.modelData
                            }
                        }
                    }
                }
            }
        }

        // Strumenti al centro.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: 40
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4

            Chip {
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 44; implicitHeight: 38
                restColor: Theme.shelfLow
                iconName: "undo"; tip: "Annulla (Ctrl+Z)"
                enabled: canvas.canUndo
                onClicked: window.run(() => canvas.undo())
            }
            Chip {
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 44; implicitHeight: 38
                restColor: Theme.shelfLow
                iconName: "redo"; tip: "Ripeti (Ctrl+Y)"
                enabled: canvas.canRedo
                onClicked: window.run(() => canvas.redo())
            }
            Item { width: 12; height: 1 }

            Repeater {
                model: toolModel
                ShelfButton {
                    required property var model
                    iconName: model.tool
                    tint: model.tint
                    tip: model.tip
                    checked: canvas.tool === model.tool
                    onClicked: canvas.tool = model.tool
                }
            }
        }

        // Salva, tondo bianco in basso a destra.
        ShelfButton {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            iconName: "save"
            tint: Theme.ink
            tip: "Salva (Ctrl+S)"
            onClicked: window.save()
        }
    }

    // ---- Trascina un'immagine nella finestra ---------------------------------

    DropArea {
        anchors.fill: parent
        onDropped: drop => {
            if (drop.hasUrls) {
                const url = drop.urls[0]
                window.guard(() => window.openFile(url))
            }
        }
    }

    // ---- Ridimensionamento finestra senza cornice ----------------------------

    component Edge: MouseArea {
        property int edges
        enabled: !window.maximized
        visible: enabled
        cursorShape: edges === Qt.LeftEdge || edges === Qt.RightEdge ? Qt.SizeHorCursor
                   : edges === Qt.TopEdge || edges === Qt.BottomEdge ? Qt.SizeVerCursor
                   : edges === (Qt.TopEdge | Qt.LeftEdge) || edges === (Qt.BottomEdge | Qt.RightEdge)
                     ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
        onPressed: window.startSystemResize(edges)
    }

    Item {
        anchors.fill: parent
        z: 100
        Edge { edges: Qt.LeftEdge; width: 5; height: parent.height }
        Edge { edges: Qt.RightEdge; width: 5; height: parent.height; x: parent.width - width }
        Edge { edges: Qt.TopEdge; height: 5; width: parent.width }
        Edge { edges: Qt.BottomEdge; height: 5; width: parent.width; y: parent.height - height }
        Edge { edges: Qt.TopEdge | Qt.LeftEdge; width: 10; height: 10 }
        Edge { edges: Qt.TopEdge | Qt.RightEdge; width: 10; height: 10; x: parent.width - width }
        Edge { edges: Qt.BottomEdge | Qt.LeftEdge; width: 10; height: 10; y: parent.height - height }
        Edge { edges: Qt.BottomEdge | Qt.RightEdge; width: 10; height: 10; x: parent.width - width; y: parent.height - height }
    }

    // ---- Finestre di dialogo -------------------------------------------------

    FileDialog {
        id: openDialog
        title: "Apri immagine"
        nameFilters: ["Immagini (*.png *.jpg *.jpeg *.bmp *.gif *.webp)", "Tutti i file (*)"]
        onAccepted: window.openFile(selectedFile)
    }
    FileDialog {
        id: saveDialog
        property var then: null
        title: "Salva immagine"
        fileMode: FileDialog.SaveFile
        defaultSuffix: "png"
        nameFilters: ["PNG (*.png)", "JPEG (*.jpg *.jpeg)", "Bitmap (*.bmp)"]
        onAccepted: if (canvas.save(selectedFile) && then) then()
    }

    AppDialog {
        id: confirmDialog
        title: "Salvare le modifiche?"
        acceptText: "Salva"
        extraText: "Non salvare"
        onAccepted: window.save(window.pendingAction)
        onExtra: window.pendingAction()
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: "«" + canvas.fileName + "» ha modifiche non salvate."
            color: Theme.textMuted
            font.family: Theme.font
        }
    }

    AppDialog {
        id: errorDialog
        property string message
        title: "Errore"
        rejectText: ""
        Text {
            width: parent.width
            wrapMode: Text.Wrap
            text: errorDialog.message
            color: Theme.textMuted
            font.family: Theme.font
        }
    }

    AppDialog {
        id: newDialog
        function openFresh() {
            newWidth.text = "1100"
            newHeight.text = "640"
            open()
        }
        title: "Nuova immagine"
        acceptText: "Crea"
        onAccepted: {
            if (newWidth.value > 0 && newHeight.value > 0) {
                canvas.newImage(newWidth.value, newHeight.value)
                Qt.callLater(window.fit)
            }
        }
        NumberField { id: newWidth; label: "Larghezza" }
        NumberField { id: newHeight; label: "Altezza" }
    }

    AppDialog {
        id: sizeDialog
        property bool scaling: true
        property bool keepRatio: true
        property real ratio: 1

        function openFor(scale) {
            scaling = scale
            ratio = canvas.imageSize.width / canvas.imageSize.height
            sizeWidth.text = canvas.imageSize.width
            sizeHeight.text = canvas.imageSize.height
            open()
        }
        title: scaling ? "Ridimensiona immagine" : "Dimensioni foglio"
        onAccepted: {
            if (sizeWidth.value <= 0 || sizeHeight.value <= 0)
                return
            if (scaling)
                canvas.scaleImage(sizeWidth.value, sizeHeight.value)
            else
                canvas.resizeCanvas(sizeWidth.value, sizeHeight.value)
        }

        NumberField {
            id: sizeWidth
            label: "Larghezza"
            onEdited: if (sizeDialog.scaling && sizeDialog.keepRatio && value > 0)
                          sizeHeight.text = Math.max(1, Math.round(value / sizeDialog.ratio))
        }
        NumberField {
            id: sizeHeight
            label: "Altezza"
            onEdited: if (sizeDialog.scaling && sizeDialog.keepRatio && value > 0)
                          sizeWidth.text = Math.max(1, Math.round(value * sizeDialog.ratio))
        }
        Chip {
            visible: sizeDialog.scaling
            text: "Mantieni proporzioni"
            restColor: Theme.shelfLow
            checked: sizeDialog.keepRatio
            onClicked: sizeDialog.keepRatio = !sizeDialog.keepRatio
        }
    }

    ColorPickerDialog {
        id: colorDialog
        property bool primary: true
        function edit(isPrimary) {
            primary = isPrimary
            openWith(isPrimary ? canvas.primaryColor : canvas.secondaryColor)
        }
        onChosen: result => {
            if (primary)
                canvas.primaryColor = result
            else
                canvas.secondaryColor = result
        }
    }
}

import QtQuick
import QtQuick.Shapes

// Icone a tratto su griglia 24x24, disegnate a mano (nessun file esterno).
Item {
    id: root
    property string name
    property color color: Theme.text
    property real size: 20
    property real stroke: 2

    readonly property var paths: ({
        select: "M4 7V5a1 1 0 0 1 1-1h2 M10 4h4 M17 4h2a1 1 0 0 1 1 1v2 M20 10v4 M20 17v2a1 1 0 0 1-1 1h-2 M14 20h-4 M7 20H5a1 1 0 0 1-1-1v-2 M4 14v-4",
        pencil: "M4 20l1-5L16 4l4 4L9 19z M13.5 6.5l4 4",
        brush: "M20 4c-5 2-9 6-11 9l2 2c3-2 7-6 9-11z M9 14c-3 0-3 3-5 5c3 1.5 7 0 7-3",
        fill: "M10 4l8 8l-7 7l-7-7z M8 2l3 3 M4 12h14 M20 15c0 0-2 2.5-2 4a2 2 0 0 0 4 0c0-1.500-2-4-2-4z",
        text: "M5 7V5h14v2 M12 5v14 M9 19h6",
        eraser: "M8 20l-5-5l11-11l7 7l-9 9z M9 9l7 7 M12 20h9",
        picker: "M13 7l4 4 M15 9l-9 9l-3 3v-3l9-9 M15 5l2-2a2 2 0 0 1 3 0l1 1a2 2 0 0 1 0 3l-2 2l-1 1l-5-5z",
        zoom: "M10.5 4a6.5 6.5 0 1 0 0.01 0z M15.5 15.5L20 20 M10.500 8v5 M8 10.500h5",
        shape: "M4 4h9v9H4z M15 11a5 5 0 1 0 0.01 0z",
        undo: "M9 6L4 11l5 5 M4 11h10a6 6 0 0 1 6 6v1",
        redo: "M15 6l5 5l-5 5 M20 11H10a6 6 0 0 0-6 6v1",
        save: "M5 4h11l4 4v11a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1z M8 4v5h7V4 M7 20v-6h10v6",
        minimize: "M6 12h12",
        maximize: "M8 6h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z",
        close: "M7 7l10 10 M17 7L7 17",
        plus: "M12 5v14 M5 12h14",
        minus: "M5 12h14",
        fit: "M4 9V4h5 M15 4h5v5 M20 15v5h-5 M9 20H4v-5",
        check: "M5 12.5l4.500 4.500L19 7",
        swap: "M7 4L4 7l3 3 M4 7h9a5 5 0 0 1 5 5v8 M15 17l3 3l3-3",
        crop: "M6 2v16h16 M2 6h16v16",
        copy: "M9 9h11v11H9z M5 15H4V4h11v1",
        cut: "M6 4l10 13 M18 4L8 17 M6 16a2.500 2.500 0 1 0 0.01 0z M18 16a2.500 2.500 0 1 0 0.01 0z",
        trash: "M4 7h16 M9 7V4h6v3 M6 7l1 13h10l1-13 M10 11v5 M14 11v5",
        bold: "M7 5h6a3.500 3.500 0 0 1 0 7H7z M7 12h7a3.500 3.500 0 0 1 0 7H7z",
        italic: "M10 5h8 M6 19h8 M14 5l-4 14",

        round: "M4 17c4-9 7 3 11-3s3-7 5-8",
        calligraphy: "M5 19L19 5 M5 15l10-10 M9 19L19 9",
        marker: "M14 4l6 6l-9 9H5v-6z M10 8l6 6",
        highlighter: "M9 11l4 4l8-8l-4-4z M9 11l-3 6h7v-2 M3 21h12",
        spray: "M8 10h6v11H8z M9 10V7h4v3 M17 5h0.1 M20 4h0.1 M18 8h0.1 M21 8h0.1 M20 12h0.1",

        line: "M5 19L19 5",
        rect: "M4 6h16v12H4z",
        roundrect: "M8 6h8a4 4 0 0 1 4 4v4a4 4 0 0 1-4 4H8a4 4 0 0 1-4-4v-4a4 4 0 0 1 4-4z",
        ellipse: "M12 4a8 8 0 1 0 0.01 0z",
        triangle: "M12 4l9 16H3z",
        righttriangle: "M5 4l15 16H5z",
        diamond: "M12 3l9 9l-9 9l-9-9z",
        pentagon: "M12 3l9 7l-3.500 10h-11L3 10z",
        hexagon: "M7.500 4h9l4.500 8l-4.500 8h-9L3 12z",
        arrow: "M3 9h9V4l9 8l-9 8v-5H3z",
        star: "M12 3l2.600 6h6.400l-5 4.300l1.900 6.700L12 16.300L6.100 20L8 13.300L3 9h6.400z",
        heart: "M12 20C5 15 3 12 3 8.500C3 4 10 3 12 8c2-5 9-4 9 0.500C21 12 19 15 12 20z",

        outline: "M5 5h14v14H5z",
        filled: "M5 5h14v14H5z",
        both: "M4 4h16v16H4z M8 8h8v8H8z"
    })

    implicitWidth: size
    implicitHeight: size

    Shape {
        width: 24
        height: 24
        scale: root.size / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.color
            strokeWidth: root.stroke
            fillColor: root.name === "filled" ? root.color : "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.paths[root.name] ?? "" }
        }
    }
}

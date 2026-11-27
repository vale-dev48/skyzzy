pragma Singleton
import QtQuick

// Palette: neri blu-notte, ardesia della shelf, blu Google. Niente viola.
QtObject {
    readonly property color background: "#07090e"
    readonly property color surface: "#10141c"
    readonly property color shelf: "#222a3a"
    readonly property color shelfLow: "#1a212e"
    readonly property color hover: "#303a4f"
    readonly property color outline: "#39435a"
    readonly property color text: "#eef0f3"
    readonly property color textMuted: "#9aa4b2"
    readonly property color accent: "#8ab4f8"
    readonly property color accentStrong: "#4285f4"
    readonly property color accentText: "#06214a"
    readonly property color red: "#ea4335"
    readonly property color yellow: "#f9ab00"
    readonly property color green: "#1e8e3e"
    readonly property color blue: "#1a73e8"
    readonly property color teal: "#00897b"
    readonly property color orange: "#e8710a"
    readonly property color ink: "#202124"

    readonly property int radiusSmall: 12
    readonly property int radius: 18
    readonly property int radiusLarge: 28

    readonly property string font: {
        const available = Qt.fontFamilies()
        for (const name of ["Google Sans Flex", "Google Sans", "Product Sans", "Segoe UI Variable Text"])
            if (available.indexOf(name) >= 0)
                return name
        return "Segoe UI"
    }
}

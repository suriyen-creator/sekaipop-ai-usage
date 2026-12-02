import QtQuick

// A rounded box leaned to the right, like the shell's own Slant (section tabs, gauge segments).
Item {
    id: root
    property real skew: 0.2
    property real radius: 8
    property color color: "transparent"
    property Gradient gradient: null
    property color borderColor: "transparent"
    property real borderWidth: 0
    readonly property real lean: skew * height

    Rectangle {
        x: root.lean / 2
        width: Math.max(0, root.width - root.lean)
        height: root.height
        radius: Math.min(root.radius, height / 2)
        color: root.color
        gradient: root.gradient
        border.width: root.borderWidth
        border.color: root.borderColor
        antialiasing: true
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(1, -root.skew, 0, root.skew * root.height / 2,
                                 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        }
    }
}

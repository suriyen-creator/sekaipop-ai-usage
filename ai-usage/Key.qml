import QtQuick

// A keycap like the shell's Pill: hard shadow under, outline, a pale ring inside, a fill.
Item {
    id: root
    property color fill
    property Gradient fillGradient: null
    property color line
    property color ring
    property color shadow
    property real shadowDy: 3
    property real radius: 10
    property real ringWidth: 3
    default property alias content: body.data

    Rectangle {
        y: root.shadowDy
        width: root.width
        height: root.height - root.shadowDy
        radius: root.radius
        color: root.shadow
        antialiasing: true
    }
    Rectangle {
        id: body
        width: root.width
        height: root.height - root.shadowDy
        radius: root.radius
        color: root.line
        antialiasing: true
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            radius: root.radius - 2
            color: root.ring
            antialiasing: true
            Rectangle {
                anchors.fill: parent
                anchors.margins: root.ringWidth
                radius: Math.max(2, root.radius - 2 - root.ringWidth)
                color: root.fill
                gradient: root.fillGradient
                antialiasing: true
            }
        }
    }
}

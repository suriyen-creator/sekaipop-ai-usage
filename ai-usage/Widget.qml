import QtQuick

// The desktop widget: the same body on the card's colours. Its size follows the `widgetSize`
// setting (60-200 %); Ctrl + scroll on it changes that. Dragging is still the shell's.
Item {
    id: root
    required property var host

    readonly property real k: Math.max(0.6, Math.min(2, (root.host.settings.widgetSize || 100) / 100))

    implicitWidth: Math.round(320 * root.k)
    implicitHeight: Math.round((list.implicitHeight + 28) * root.k)

    property real wave: 1
    NumberAnimation { id: fill; target: root; property: "wave"; from: 0; to: 1; duration: 750 }
    onVisibleChanged: if (visible) fill.restart()
    Component.onCompleted: fill.restart()

    Item {
        width: 320
        height: list.implicitHeight + 28
        scale: root.k
        transformOrigin: Item.TopLeft

        UsageList {
            id: list
            x: 14
            y: 14
            width: parent.width - 28
            compact: true
            card: true
            svc: root.host.service
            t: root.host.theme
            wave: root.wave
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: (w) => {
            if (!(w.modifiers & Qt.ControlModifier)) { w.accepted = false; return }
            const v = (root.host.settings.widgetSize || 100) + (w.angleDelta.y > 0 ? 5 : -5)
            root.host.setSetting("widgetSize", Math.max(60, Math.min(200, v)))
        }
    }
}

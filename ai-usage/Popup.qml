import QtQuick

// The card under the bar entry (the shell draws the card; this is its face).
// Its size follows the `popupSize` setting (70-160 %); Ctrl + scroll on it changes that too.
Item {
    id: root
    required property var host

    readonly property real k: Math.max(0.7, Math.min(1.6, (root.host.settings.popupSize || 100) / 100))

    implicitWidth: Math.round(336 * root.k)
    implicitHeight: Math.round((list.implicitHeight + 30) * root.k)

    property real wave: 1
    NumberAnimation { id: fill; target: root; property: "wave"; from: 0; to: 1; duration: 750 }
    Connections {
        target: root.host.popup
        function onOpenChanged() { if (root.host.popup.open) fill.restart() }
    }
    Component.onCompleted: fill.restart()

    Item {
        width: 336
        height: list.implicitHeight + 30
        scale: root.k
        transformOrigin: Item.TopLeft

        UsageList {
            id: list
            x: 16
            y: 14
            width: parent.width - 32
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
            const v = (root.host.settings.popupSize || 100) + (w.angleDelta.y > 0 ? 5 : -5)
            root.host.setSetting("popupSize", Math.max(70, Math.min(160, v)))
        }
    }
}

import QtQuick

// The bar entry: an icon and one number per provider ("CL 23  CX 64  GM 3"), the highest window
// by default. The shell draws the pill and opens the popup on a left click.
Item {
    id: root

    required property var host

    readonly property var svc: root.host.service
    readonly property var items: {
        const out = []
        const ps = root.svc ? root.svc.providers : []
        for (const p of ps) {
            const v = root.svc.headline(p, root.host.settings.barShows)
            out.push({ letter: p.short || p.name.charAt(0), pct: v, hot: v >= 80 })
        }
        return out
    }

    property string tip: {
        const ps = root.svc ? root.svc.providers : []
        return ps.map(p => p.name + ": " + (p.windows || []).map(w => w.label + " " + Math.round(Number(w.pct) || 0) + "%").join(", ")).join("\n") || "AI usage"
    }
    property bool present: true

    implicitWidth: flow.implicitWidth
    implicitHeight: flow.implicitHeight

    Grid {
        id: flow
        columns: root.host.bar.vertical ? 1 : 99
        spacing: root.host.bar.vertical ? 1 : 6
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Text {
            text: "monitoring"
            color: root.host.bar.ink
            font.family: root.host.theme.iconFont
            font.pixelSize: 18
        }

        Repeater {
            model: root.items
            Text {
                required property var modelData
                text: modelData.letter + " " + (modelData.pct < 0 ? "–" : Math.round(modelData.pct))
                color: modelData.hot ? root.host.theme.warnFill : root.host.bar.ink
                font.family: root.host.theme.fontFamily
                font.pixelSize: root.host.bar.vertical ? 10 : 12
                font.weight: Font.ExtraBold
                font.styleName: root.host.theme.fontStyleBold
            }
        }
    }
}

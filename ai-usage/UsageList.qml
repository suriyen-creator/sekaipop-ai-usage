import QtQuick

// The body of the popup and of the desktop widget, drawn in the shell's own language (as in
// its Resource popup): per provider a section tab with a diamond, a tilted judgement stamp
// (CHILL ... MAXED), and per limit window a keycap (5H / 7D), eight slanted segments that fill
// mint -> cyan (yellow, pink, red as it climbs), the percent and when it resets.
// `card` picks the desktop card's colours (p...) instead of the bar popup's.
Column {
    id: root

    property var svc: null
    property var t: null
    property bool card: false
    property bool compact: false
    // 0 -> 1 when shown: the segments fill in one after another.
    property real wave: 1

    readonly property var providers: root.svc ? root.svc.providers : []

    // ----- colours: the bar popup family or the card family
    readonly property color ink: root.card ? root.t.pInk : root.t.ink
    readonly property color inkSub: root.card ? root.t.pInkSub : root.t.inkSub
    readonly property color line: root.card ? root.t.pLine : root.t.line
    readonly property color hover: root.card ? root.t.pSurfaceHover : root.t.surfaceHover
    readonly property color ring: root.card ? root.t.pRingWhite : root.t.ringWhite
    readonly property color shadow: root.card ? root.t.pLineShadow : root.t.lineShadow
    readonly property color gem: root.t.dark ? root.t.accentMint : root.t.colBorder

    // ----- the judgement, as the Resource popup's (tierOf, words, tierFill)
    readonly property var words: ["CHILL", "STEADY", "BUSY", "HEAVY", "MAXED"]
    readonly property var tierFill: [root.t.accentMint, root.t.accentMint, "#FFE066", "#FF9ECB", "#e0575b"]
    function tierOf(p) { return p >= 90 ? 4 : p >= 75 ? 3 : p >= 50 ? 2 : p >= 20 ? 1 : 0 }
    function maxPct(p) {
        let m = 0
        for (const w of (p.windows || [])) m = Math.max(m, Number(w.pct) || 0)
        return m
    }
    function clamp01(v) { return Math.max(0, Math.min(1, v)) }

    Gradient {
        id: accent
        GradientStop { position: 0.0; color: root.t.accentMint }
        GradientStop { position: 1.0; color: root.t.accentCyan }
    }

    spacing: root.compact ? 10 : 14

    Text {
        visible: root.providers.length === 0
        text: root.svc && root.svc.error !== "" ? root.svc.error : "Loading…"
        color: root.inkSub
        font.family: root.t.fontFamily
        font.pixelSize: 12
        font.weight: Font.Bold
        width: root.width
        wrapMode: Text.Wrap
    }

    Repeater {
        model: root.providers

        Column {
            id: prov
            required property var modelData
            readonly property int tier: root.tierOf(root.maxPct(prov.modelData))
            width: root.width
            spacing: 6

            // ===== head: section tab, plan, stamp
            Item {
                width: prov.width
                height: 26

                Slant {
                    id: tab
                    anchors.verticalCenter: parent.verticalCenter
                    height: 24
                    width: Math.ceil(tabText.implicitWidth + 40 + tab.lean)
                    skew: 0.22
                    radius: 8
                    color: root.t.chipFill
                    borderColor: root.line
                    borderWidth: 2

                    Rectangle {
                        x: tab.lean / 2 + 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 7; height: 7
                        radius: 2
                        rotation: 45
                        color: root.gem
                        border.width: 2
                        border.color: root.t.chipFill
                        antialiasing: true
                    }
                    Text {
                        id: tabText
                        x: tab.lean / 2 + 26
                        anchors.verticalCenter: parent.verticalCenter
                        text: String(prov.modelData.name).toUpperCase()
                        color: root.t.chipInk
                        font.family: root.t.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.ExtraBold
                        font.styleName: root.t.fontStyleBold
                        font.letterSpacing: 1.2
                    }
                }

                Text {
                    anchors.left: tab.right
                    anchors.leftMargin: 6
                    anchors.right: stamp.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property string age: root.svc ? root.svc.ageText(prov.modelData.updated) : ""
                    text: !prov.modelData.ok ? prov.modelData.error
                          : String(prov.modelData.plan).toUpperCase() + (age !== "" ? " · " + age : "")
                    color: root.inkSub
                    font.family: root.t.fontFamily
                    font.pixelSize: 9
                    font.weight: Font.ExtraBold
                    font.styleName: root.t.fontStyleBold
                    font.letterSpacing: 0.4
                    elide: Text.ElideRight
                }

                Key {
                    id: stamp
                    visible: prov.modelData.ok
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: stampText.implicitWidth + 24
                    height: 26
                    rotation: 4
                    radius: 10
                    fill: root.t.chipFill
                    line: root.line
                    ring: root.ring
                    shadow: root.shadow

                    Text {
                        id: stampText
                        anchors.centerIn: parent
                        text: root.words[prov.tier]
                        color: root.t.dark ? (prov.tier === 4 ? "#ff8a92" : root.t.accentMint)
                                           : (prov.tier === 4 ? "#c93a40" : root.t.colBorder)
                        font.family: root.t.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.ExtraBold
                        font.styleName: root.t.fontStyleBold
                        font.letterSpacing: 0.6
                    }
                }
            }

            // ===== one row per window: keycap, gauge, numbers
            Repeater {
                model: prov.modelData.windows

                Item {
                    id: win
                    required property var modelData
                    required property int index
                    readonly property real pct: Math.max(0, Math.min(100, Number(win.modelData.pct) || 0))
                    readonly property int tier: root.tierOf(win.pct)
                    width: prov.width
                    height: root.compact ? 34 : 40

                    Key {
                        id: cap
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44
                        height: root.compact ? 30 : 34
                        radius: 10
                        ringWidth: 3
                        fillGradient: accent
                        line: root.line
                        ring: root.ring
                        shadow: root.shadow

                        Text {
                            anchors.centerIn: parent
                            text: String(win.modelData.label).toUpperCase()
                            color: root.t.colBorder
                            font.family: root.t.fontFamily
                            font.pixelSize: String(win.modelData.label).length > 3 ? 8 : 12
                            font.weight: Font.ExtraBold
                            font.styleName: root.t.fontStyleBold
                            elide: Text.ElideRight
                            width: Math.min(implicitWidth, cap.width - 12)
                        }
                    }

                    Rectangle {
                        id: track
                        x: cap.width + 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - nums.width - 8
                        height: root.compact ? 26 : 30
                        radius: 11
                        color: Qt.rgba(root.t.colBorder.r, root.t.colBorder.g, root.t.colBorder.b, 0.28)
                        border.width: 2
                        border.color: root.line
                        antialiasing: true

                        Item {
                            id: gauge
                            x: 6
                            y: 4
                            width: track.width - 12
                            height: track.height - 8
                            readonly property int n: 8
                            readonly property real gap: 2
                            readonly property real skew: 0.2
                            readonly property real lean: gauge.height * gauge.skew
                            // each segment's upright body, then the lean on top (as Slant draws it)
                            readonly property real body: Math.max(6, (gauge.width - gauge.lean - (gauge.n - 1) * gauge.gap) / gauge.n)
                            readonly property real segW: gauge.body + gauge.lean
                            readonly property real pitch: gauge.body + gauge.gap

                            Repeater {
                                model: gauge.n
                                Item {
                                    id: seg
                                    required property int index
                                    x: seg.index * gauge.pitch
                                    width: gauge.segW
                                    height: gauge.height
                                    readonly property real f: root.clamp01(win.pct / 100 * gauge.n - seg.index)
                                    readonly property real show: root.clamp01((root.wave * 650 - seg.index * 45 - win.index * 60) / 250)
                                    opacity: Math.min(1, seg.show * 3)
                                    scale: 0.85 + 0.15 * seg.show

                                    Slant {
                                        anchors.fill: parent
                                        skew: gauge.skew
                                        radius: 6
                                        color: root.hover
                                        borderColor: root.line
                                        borderWidth: 2
                                    }
                                    Slant {
                                        visible: seg.f > 0
                                        height: parent.height
                                        width: seg.f >= 1 ? parent.width
                                               : gauge.lean + Math.max(6, (parent.width - gauge.lean) * seg.f)
                                        skew: gauge.skew
                                        radius: 5
                                        color: win.tier >= 2 ? root.tierFill[win.tier] : "transparent"
                                        gradient: win.tier >= 2 ? null : accent
                                        borderColor: root.line
                                        borderWidth: 2
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        id: nums
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: root.compact ? 70 : 76
                        spacing: -1

                        Text {
                            anchors.right: parent.right
                            text: Math.round(win.pct) + "%"
                            color: win.tier === 4 ? (root.t.dark ? "#ff8a92" : "#c93a40") : root.ink
                            font.family: root.t.fontFamily
                            font.pixelSize: root.compact ? 15 : 17
                            font.weight: Font.ExtraBold
                            font.styleName: root.t.fontStyleBold
                        }
                        Text {
                            anchors.right: parent.right
                            visible: !!win.modelData.resets
                            text: root.svc ? root.svc.untilText(win.modelData.resets) : ""
                            color: root.inkSub
                            font.family: root.t.fontFamily
                            font.pixelSize: 9
                            font.weight: Font.ExtraBold
                            font.styleName: root.t.fontStyleBold
                        }
                    }
                }
            }
        }
    }
}

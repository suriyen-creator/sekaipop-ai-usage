import QtQuick
import Quickshell.Io

// One fetch shared by the bar entry on every monitor, the popup and the desktop widget.
// Runs usage.py (one short python process) only while something shows it: slowly while it
// is the bar alone, faster while the popup or the widget is up. The network answers
// (Claude, Codex) are cached by usage.py itself, so a fast pace never means more requests.
QtObject {
    id: root

    required property var host

    property var providers: []
    property string error: ""
    property real now: Date.now() / 1000

    readonly property bool hurried: root.host.wanted.indexOf("popup") >= 0 || root.host.wanted.indexOf("widget") >= 0

    function refresh() {
        if (proc.running)
            return
        const s = root.host.settings
        const cmd = ["python3", "-I", "-S", root.host.path("usage.py"),
                     "--claude-ttl", String(Math.max(1, s.claudeCacheMinutes) * 60)]
        if (!s.showClaude)
            cmd.push("--no-claude")
        if (!s.showCodex)
            cmd.push("--no-codex")
        if (!s.showAgy)
            cmd.push("--no-agy")
        proc.command = cmd
        proc.running = true
    }

    property Timer timer: Timer {
        running: root.host.working
        repeat: true
        triggeredOnStart: true
        interval: root.hurried ? Math.max(15, root.host.settings.openSeconds) * 1000
                               : Math.max(1, root.host.settings.barMinutes) * 60000
        onTriggered: root.refresh()
    }

    // Opening the popup or the widget asks for fresh numbers at once.
    onHurriedChanged: if (root.hurried) root.refresh()

    property Process proc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    root.providers = d.providers || []
                    root.now = d.now || Date.now() / 1000
                    root.error = ""
                } catch (e) {
                    root.error = "usage.py gave no answer"
                }
            }
        }
        onExited: (code) => { if (code !== 0) root.error = "usage.py failed (" + code + ")" }
    }

    // The highest percent of a provider's windows (or its first, the 5 h one).
    function headline(p, mode) {
        if (!p || !p.windows || p.windows.length === 0)
            return -1
        if (mode === "short")
            return Number(p.windows[0].pct) || 0
        let m = 0
        for (const w of p.windows)
            m = Math.max(m, Number(w.pct) || 0)
        return m
    }

    function span(sec) {
        sec = Math.max(0, Math.round(sec))
        const d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60)
        return d > 0 ? d + "d " + h + "h" : h > 0 ? h + "h " + m + "m" : m + "m"
    }
    function untilText(t) { return t ? "RESETS " + root.span(t - Date.now() / 1000).toUpperCase() : "" }
    // Only says something when the numbers are old (a provider that could not be asked just now).
    function ageText(t) {
        if (!t)
            return ""
        const a = Date.now() / 1000 - t
        return a < 900 ? "" : root.span(a).toUpperCase() + " AGO"
    }
}

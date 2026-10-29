import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    // ---- palette ----
    readonly property color cBg:    "#0d0e12"
    readonly property color cText:  "#e8ebf0"
    readonly property color cDim:   "#aeb4c0"
    readonly property color cCpu:   "#4ea1ff"
    readonly property color cGpu:   "#7ee787"
    readonly property color cMem:   "#ffb454"
    readonly property color cDisk:  "#bd93f9"
    readonly property color cNet:   "#56d4dd"
    readonly property color cWarn:  "#ff7b72"
    readonly property color cTemp:  Qt.rgba(0.68, 0.70, 0.75, 1)

    // ---- live stats, keyed by stats.sh output ----
    property var s: ({})
    readonly property var cores: {
        var a = []
        for (var i = 0; i < 32; i++) a.push(parseFloat(s["cpu" + i]) || 0)
        return a
    }
    readonly property var procs: {
        var a = []
        for (var i = 0; i < 5; i++) {
            var v = s["proc" + i]
            if (v) { var p = v.split(" "); a.push({ cpu: p[0], mem: p[1], name: p.slice(2).join(" ") }) }
        }
        return a
    }
    readonly property bool gaming: !!(s.fps && ("" + s.fps).length > 0)
    readonly property string fpsText: gaming ? s.fps : "—"
    readonly property bool hasCpuPower: !!(s.cpu_power && ("" + s.cpu_power).length > 0)
    readonly property int totalPower: Math.round(n("gpu_power") + (hasCpuPower ? n("cpu_power") : 0))
    readonly property bool npPlaying: !!(s.np && ("" + s.np).replace("§", "").length > 0)
    readonly property string npTitle: npPlaying ? ("" + s.np).split("§")[0] : ""
    readonly property string npArtist: npPlaying ? (("" + s.np).split("§")[1] || "") : ""
    function n(key) { return parseFloat(s[key]) || 0 }
    function fmtUptime(sec) {
        sec = parseInt(sec) || 0
        var d = Math.floor(sec / 86400), h = Math.floor((sec % 86400) / 3600), m = Math.floor((sec % 3600) / 60)
        if (d > 0) return d + "d " + h + "h"
        if (h > 0) return h + "h " + m + "m"
        return m + "m"
    }

    // ---- formatters ----
    function fmtSize(b) {
        b = parseFloat(b) || 0
        if (b >= 1099511627776) return (b / 1099511627776).toFixed(2) + " TiB"
        if (b >= 1073741824)    return (b / 1073741824).toFixed(b >= 10737418240 ? 0 : 1) + " GiB"
        if (b >= 1048576)       return (b / 1048576).toFixed(0) + " MiB"
        return (b / 1024).toFixed(0) + " KiB"
    }
    function fmtRate(b) {
        b = parseFloat(b) || 0
        if (b >= 1048576) return (b / 1048576).toFixed(1) + " MB/s"
        if (b >= 1024)    return (b / 1024).toFixed(0) + " KB/s"
        return b.toFixed(0) + " B/s"
    }
    // accent that warms toward red as ratio (0..1) rises
    function heat(ratio, base) {
        var r = Math.max(0, Math.min(1, ratio))
        return Qt.rgba(base.r + (1 - base.r) * r,
                       base.g * (1 - 0.55 * r),
                       base.b * (1 - 0.78 * r), 1)
    }

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    // ---- data source: poll stats.sh ----
    readonly property string scriptCmd:
        "bash '" + Qt.resolvedUrl("../code/stats.sh").toString().replace(/^file:\/\//, "") + "'"

    P5Support.DataSource {
        id: statsSource
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            disconnectSource(sourceName)
            var out = (data && data.stdout) ? data.stdout : ""
            var o = {}
            var lines = out.split("\n")
            for (var i = 0; i < lines.length; i++) {
                var p = lines[i].split("|")
                if (p.length === 2) o[p[0]] = p[1]
            }
            root.s = o
        }
        function poll() { connectSource(root.scriptCmd) }
    }

    Timer {
        interval: 2200; running: true; repeat: true; triggeredOnStart: true
        onTriggered: statsSource.poll()
    }

    // clock
    property string clock: ""
    Timer {
        interval: 1000; running: true; repeat: true; triggeredOnStart: true
        onTriggered: root.clock = Qt.formatTime(new Date(), "HH:mm:ss")
    }

    fullRepresentation: Item {
        Layout.minimumWidth: 300
        Layout.preferredWidth: 450
        Layout.minimumHeight: 500
        Layout.preferredHeight: 1920
        implicitWidth: 450
        implicitHeight: 1920

        // Transparent widget so the LCD wallpaper shows through. Cards stack at
        // the top at their natural height (no fillHeight distribution).
        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            spacing: 14

            // ---------- header ----------
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "NORTH XL"
                    color: root.cText
                    font { family: "DejaVu Sans Mono"; pixelSize: 26; bold: true; letterSpacing: 4 }
                    Layout.fillWidth: true
                }
                Text {
                    text: root.clock
                    color: root.cDim
                    font { family: "DejaVu Sans Mono"; pixelSize: 20 }
                }
            }

            // ---------- Now Playing (only when media is active) ----------
            Card {
                visible: root.npPlaying
                title: "NOW PLAYING" + (root.s.np_status === "Paused" ? "  ❚❚" : "  ♪")
                accent: root.cNet
                Text {
                    text: root.npTitle
                    color: root.cText; Layout.fillWidth: true; elide: Text.ElideRight
                    font { family: "DejaVu Sans Mono"; pixelSize: 17; bold: true }
                }
                Text {
                    text: root.npArtist
                    visible: root.npArtist.length > 0
                    color: root.cDim; Layout.fillWidth: true; elide: Text.ElideRight
                    font { family: "DejaVu Sans Mono"; pixelSize: 14 }
                }
            }

            // ---------- CPU ----------
            Card {
                title: "CPU"
                accent: root.cCpu
                Bar {
                    label: "Load"; value: root.n("cpu"); accent: root.heat(root.n("cpu") / 100, root.cCpu)
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    Text { text: "Tctl " + root.n("cpu_temp").toFixed(0) + "°"
                           color: root.heat((root.n("cpu_temp") - 40) / 50, root.cTemp)
                           font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Text { text: "CCD1 " + root.n("tccd1").toFixed(0) + "°"
                           color: root.cDim; font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Text { text: "CCD2 " + root.n("tccd2").toFixed(0) + "°"
                           color: root.cDim; font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Item { Layout.fillWidth: true }
                }
                CoreGrid { loads: root.cores; accent: root.cCpu }
            }

            // ---------- GPU ----------
            Card {
                title: "GPU  ·  RTX 5080"
                accent: root.cGpu
                Bar { label: "Usage"; value: root.n("gpu_pct"); accent: root.heat(root.n("gpu_pct") / 100, root.cGpu) }
                Bar {
                    label: "VRAM"; value: root.n("vram_total") > 0 ? 100 * root.n("vram_used") / root.n("vram_total") : 0
                    valueText: root.fmtSize(root.n("vram_used")) + " / " + root.fmtSize(root.n("vram_total"))
                    accent: root.cGpu
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    Text { text: root.n("gpu_temp").toFixed(0) + "°C"
                           color: root.heat((root.n("gpu_temp") - 40) / 50, root.cTemp)
                           font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Text { text: "Fan " + root.n("gpu_fan").toFixed(0) + "%"
                           color: root.cDim; font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Text { text: root.n("gpu_clock").toFixed(0) + " MHz"
                           color: root.cDim; font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Text { text: root.n("gpu_power").toFixed(0) + " W"
                           color: root.cDim; font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Item { Layout.fillWidth: true }
                }
                // in-game FPS (via MangoHud) — bright when a game is running, "—" when idle
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "FPS"; color: root.cDim; Layout.fillWidth: true
                           font { family: "DejaVu Sans Mono"; pixelSize: 16 } }
                    Text { text: root.fpsText
                           color: root.gaming ? root.cGpu : root.cDim
                           font { family: "DejaVu Sans Mono"; pixelSize: 30; bold: true } }
                }
            }

            // ---------- Power ----------
            Card {
                title: "POWER"
                accent: root.cWarn
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "CPU"; color: root.cDim; Layout.fillWidth: true
                           font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Text { text: root.hasCpuPower ? root.n("cpu_power").toFixed(0) + " W" : "—"
                           color: root.hasCpuPower ? root.cText : root.cDim
                           font { family: "DejaVu Sans Mono"; pixelSize: 15; bold: true } }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "GPU"; color: root.cDim; Layout.fillWidth: true
                           font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Text { text: root.n("gpu_power").toFixed(0) + " W"; color: root.cText
                           font { family: "DejaVu Sans Mono"; pixelSize: 15; bold: true } }
                }
                Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.08) }
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Total"; color: root.cText; Layout.fillWidth: true
                           font { family: "DejaVu Sans Mono"; pixelSize: 16; bold: true } }
                    Text { text: root.totalPower + " W"; color: root.cWarn
                           font { family: "DejaVu Sans Mono"; pixelSize: 20; bold: true } }
                }
            }

            // ---------- Memory ----------
            Card {
                title: "MEMORY"
                accent: root.cMem
                Bar {
                    label: "RAM"; value: root.n("mem_pct")
                    valueText: root.fmtSize(root.n("mem_used")) + " / " + root.fmtSize(root.n("mem_total"))
                    accent: root.heat(root.n("mem_pct") / 100, root.cMem)
                }
                Bar {
                    label: "Swap"; value: root.n("swap_pct")
                    valueText: root.fmtSize(root.n("swap_used")) + " / " + root.fmtSize(root.n("swap_total"))
                    accent: root.heat(root.n("swap_pct") / 100, root.cMem)
                }
            }

            // ---------- Storage ----------
            Card {
                title: "STORAGE"
                accent: root.cDisk
                Bar {
                    label: "Root  /"; value: root.n("root_pct")
                    valueText: root.fmtSize(root.n("root_used")) + " / " + root.fmtSize(root.n("root_total"))
                    accent: root.heat(root.n("root_pct") / 100, root.cDisk)
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 18
                    Text { text: "R " + root.fmtRate(root.n("root_rd")); color: root.cGpu
                           font { family: "DejaVu Sans Mono"; pixelSize: 13 } }
                    Text { text: "W " + root.fmtRate(root.n("root_wr")); color: root.cWarn
                           font { family: "DejaVu Sans Mono"; pixelSize: 13 } }
                    Item { Layout.fillWidth: true }
                }
                Bar {
                    label: "Home"; value: root.n("home_pct")
                    valueText: root.fmtSize(root.n("home_used")) + " / " + root.fmtSize(root.n("home_total"))
                    accent: root.heat(root.n("home_pct") / 100, root.cDisk)
                }
                RowLayout {
                    Layout.fillWidth: true; spacing: 18
                    Text { text: "R " + root.fmtRate(root.n("home_rd")); color: root.cGpu
                           font { family: "DejaVu Sans Mono"; pixelSize: 13 } }
                    Text { text: "W " + root.fmtRate(root.n("home_wr")); color: root.cWarn
                           font { family: "DejaVu Sans Mono"; pixelSize: 13 } }
                    Item { Layout.fillWidth: true }
                }
            }

            // ---------- Network ----------
            Card {
                title: "NETWORK  ·  enp10s0"
                accent: root.cNet
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "↓  Down"; color: root.cDim; Layout.fillWidth: true; font { family: "DejaVu Sans Mono"; pixelSize: 16 } }
                    Text { text: root.fmtRate(root.n("net_rx")); color: root.cNet; font { family: "DejaVu Sans Mono"; pixelSize: 16; bold: true } }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "↑  Up"; color: root.cDim; Layout.fillWidth: true; font { family: "DejaVu Sans Mono"; pixelSize: 16 } }
                    Text { text: root.fmtRate(root.n("net_tx")); color: root.cWarn; font { family: "DejaVu Sans Mono"; pixelSize: 16; bold: true } }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Ping  1.1.1.1"; color: root.cDim; Layout.fillWidth: true
                           font { family: "DejaVu Sans Mono"; pixelSize: 16 } }
                    Text { text: root.s.ping ? root.n("ping").toFixed(0) + " ms" : "—"
                           color: !root.s.ping ? root.cDim
                                  : root.n("ping") < 30 ? root.cGpu
                                  : root.n("ping") < 80 ? root.cMem : root.cWarn
                           font { family: "DejaVu Sans Mono"; pixelSize: 16; bold: true } }
                }
            }

            // ---------- Top processes ----------
            Card {
                title: "TOP PROCESSES"
                accent: root.cWarn
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "process"; color: root.cDim; Layout.fillWidth: true
                           font { family: "DejaVu Sans Mono"; pixelSize: 12 } }
                    Text { text: "CPU"; color: root.cDim; Layout.preferredWidth: 60; horizontalAlignment: Text.AlignRight
                           font { family: "DejaVu Sans Mono"; pixelSize: 12 } }
                    Text { text: "MEM"; color: root.cDim; Layout.preferredWidth: 60; horizontalAlignment: Text.AlignRight
                           font { family: "DejaVu Sans Mono"; pixelSize: 12 } }
                }
                Repeater {
                    model: root.procs
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Text { text: modelData.name; color: root.cText; Layout.fillWidth: true; elide: Text.ElideRight
                               font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                        Text { text: modelData.cpu + "%"; color: root.cCpu; Layout.preferredWidth: 60; horizontalAlignment: Text.AlignRight
                               font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                        Text { text: modelData.mem + "%"; color: root.cMem; Layout.preferredWidth: 60; horizontalAlignment: Text.AlignRight
                               font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    }
                }
            }

            // ---------- System ----------
            Card {
                title: "SYSTEM"
                accent: root.cDisk
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Uptime"; color: root.cDim; Layout.fillWidth: true
                           font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Text { text: root.fmtUptime(root.n("uptime_s")); color: root.cText
                           font { family: "DejaVu Sans Mono"; pixelSize: 15; bold: true } }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Load avg"; color: root.cDim; Layout.fillWidth: true
                           font { family: "DejaVu Sans Mono"; pixelSize: 15 } }
                    Text { text: root.s.load ? root.s.load : "—"; color: root.cText
                           font { family: "DejaVu Sans Mono"; pixelSize: 15; bold: true } }
                }
            }
        }
    }
}

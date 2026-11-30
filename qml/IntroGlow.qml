import QtQuick

// The welcome screen's and tutorial's first-view flourish: a soft glow in your accent flies in from the top-left corner
// and settles, and a streak of light sweeps across behind the words. Driven by t, the seconds since the page appeared
// (left at 10 it simply shows the settled glow). Takes no clicks.
Item {
    id: root
    property real t: 10
    readonly property color tint: settings.accent
    readonly property bool light: settings.ground.hslLightness >= 0.5      // Classic's light page: a gentler glow, a white streak
    anchors.fill: parent

    function clamp(p) { return Math.max(0, Math.min(1, p)) }
    function easeOut(p) { p = clamp(p); return 1 - Math.pow(1 - p, 4) }
    function easeInOut(p) { p = clamp(p); return p < 0.5 ? 4 * p * p * p : 1 - Math.pow(-2 * p + 2, 3) / 2 }
    function css(c, a) { return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")" }

    Canvas {
        id: glow
        readonly property real p: root.easeOut(root.t / 1.4)
        width: 620; height: 620
        x: width * (-0.95 + 0.57 * p)
        y: height * (-0.95 + 0.51 * p)
        scale: 0.35 + 0.65 * p
        opacity: p < 0.55 ? p / 0.55 * 0.95 : 0.95 - (p - 0.55) / 0.45 * 0.45
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const g = ctx.createRadialGradient(310, 310, 0, 310, 310, 438)
            const a = root.light ? [0.45, 0.18, 0.06] : [0.85, 0.38, 0.12]
            g.addColorStop(0, root.css(root.tint, a[0]))
            g.addColorStop(0.32, root.css(root.tint, a[1]))
            g.addColorStop(0.52, root.css(root.tint, a[2]))
            g.addColorStop(0.7, root.css(root.tint, 0))
            ctx.fillStyle = g
            ctx.fillRect(0, 0, width, height)
        }
    }
    Canvas {      // an oval of light, soft on every side
        id: streak
        readonly property real p: root.easeInOut((root.t - 0.15) / 1.1)
        visible: root.t > 0.15 && root.t < 1.25
        width: 520; height: 90
        y: 120
        x: -40 + width * (-1.2 + 2.8 * p)
        rotation: -28
        opacity: p < 0.2 ? p / 0.2 : (1 - p) / 0.8
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.scale(1, height / width)
            const g = ctx.createRadialGradient(width / 2, width / 2, 0, width / 2, width / 2, width / 2)
            const c = root.light ? Qt.rgba(1, 1, 1, 1) : root.tint
            g.addColorStop(0, root.css(c, root.light ? 0.9 : 0.55))
            g.addColorStop(1, root.css(c, 0))
            ctx.fillStyle = g
            ctx.fillRect(0, 0, width, width)
        }
    }
    onTintChanged: { glow.requestPaint(); streak.requestPaint() }
    onLightChanged: { glow.requestPaint(); streak.requestPaint() }
}

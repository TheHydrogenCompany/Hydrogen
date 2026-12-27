import QtQuick
import qs.Components.Core
import qs.Settings.User as UserSettings

// Configurable Material-style shape. Set shape, color, and cornerRadius from the caller.
Item {
    id: root

    property string shape: "square"
    property color color: Colors.primary
    property color strokeColor: "transparent"
    property real strokeWidth: 0
    property real cornerRadius: UserSettings.Appearance.radius

    function regularPolygon(sides, rotation) {
        const points = []
        const cx = width / 2
        const cy = height / 2
        const radius = Math.max(0, Math.min(width, height) / 2 - strokeWidth / 2)
        for (let i = 0; i < sides; ++i) {
            const angle = rotation + Math.PI * 2 * i / sides
            points.push(Qt.point(cx + Math.cos(angle) * radius, cy + Math.sin(angle) * radius))
        }
        return points
    }

    function starPolygon() {
        const points = []
        const cx = width / 2
        const cy = height / 2
        const outer = Math.max(0, Math.min(width, height) / 2 - strokeWidth / 2)
        const inner = outer * 0.46
        for (let i = 0; i < 10; ++i) {
            const radius = i % 2 === 0 ? outer : inner
            const angle = -Math.PI / 2 + Math.PI * i / 5
            points.push(Qt.point(cx + Math.cos(angle) * radius, cy + Math.sin(angle) * radius))
        }
        return points
    }

    function drawRoundedPolygon(ctx, points, requestedRadius) {
        if (!points.length)
            return
        const corners = []
        for (let i = 0; i < points.length; ++i) {
            const previous = points[(i + points.length - 1) % points.length]
            const current = points[i]
            const next = points[(i + 1) % points.length]
            const inX = current.x - previous.x
            const inY = current.y - previous.y
            const outX = next.x - current.x
            const outY = next.y - current.y
            const inLength = Math.hypot(inX, inY)
            const outLength = Math.hypot(outX, outY)
            const radius = Math.min(Math.max(0, requestedRadius), inLength * 0.48, outLength * 0.48)
            const start = Qt.point(current.x - inX / Math.max(1, inLength) * radius,
                                   current.y - inY / Math.max(1, inLength) * radius)
            const end = Qt.point(current.x + outX / Math.max(1, outLength) * radius,
                                 current.y + outY / Math.max(1, outLength) * radius)
            corners.push({ vertex: current, start: start, end: end })
        }
        ctx.moveTo(corners[0].start.x, corners[0].start.y)
        for (let i = 0; i < corners.length; ++i) {
            const corner = corners[i]
            ctx.lineTo(corner.start.x, corner.start.y)
            ctx.quadraticCurveTo(corner.vertex.x, corner.vertex.y, corner.end.x, corner.end.y)
        }
        ctx.closePath()
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d")
            const w = width
            const h = height
            const inset = root.strokeWidth / 2
            const left = inset
            const top = inset
            const right = Math.max(left, w - inset)
            const bottom = Math.max(top, h - inset)
            const cx = (left + right) / 2
            const cy = (top + bottom) / 2
            ctx.clearRect(0, 0, w, h)
            ctx.beginPath()

            switch (root.shape.toLowerCase()) {
            case "circle":
                ctx.arc(cx, cy, Math.max(0, Math.min(right - left, bottom - top) / 2), 0, Math.PI * 2)
                break
            case "oval":
                ctx.ellipse(cx, cy, Math.max(0, (right - left) / 2), Math.max(0, (bottom - top) / 2), 0, 0, Math.PI * 2)
                break
            case "triangle":
                root.drawRoundedPolygon(ctx, [Qt.point(cx, top), Qt.point(right, bottom), Qt.point(left, bottom)], root.cornerRadius)
                break
            case "diamond":
                root.drawRoundedPolygon(ctx, [Qt.point(cx, top), Qt.point(right, cy), Qt.point(cx, bottom), Qt.point(left, cy)], root.cornerRadius)
                break
            case "pentagon":
                root.drawRoundedPolygon(ctx, root.regularPolygon(5, -Math.PI / 2), root.cornerRadius)
                break
            case "hexagon":
                root.drawRoundedPolygon(ctx, root.regularPolygon(6, -Math.PI / 2), root.cornerRadius)
                break
            case "heptagon":
                root.drawRoundedPolygon(ctx, root.regularPolygon(7, -Math.PI / 2), root.cornerRadius)
                break
            case "octagon":
                root.drawRoundedPolygon(ctx, root.regularPolygon(8, -Math.PI / 8), root.cornerRadius)
                break
            case "star":
                root.drawRoundedPolygon(ctx, root.starPolygon(), Math.min(root.cornerRadius, 3))
                break
            case "slanted":
                root.drawRoundedPolygon(ctx, [Qt.point(left + (right-left)*0.25, top), Qt.point(right, top),
                                              Qt.point(right - (right-left)*0.25, bottom), Qt.point(left, bottom)], root.cornerRadius)
                break
            case "arrow":
                root.drawRoundedPolygon(ctx, [Qt.point(left, cy - h*0.18), Qt.point(cx, cy - h*0.18),
                                              Qt.point(cx, top), Qt.point(right, cy), Qt.point(cx, bottom),
                                              Qt.point(cx, cy + h*0.18), Qt.point(left, cy + h*0.18)], root.cornerRadius)
                break
            case "arch":
                ctx.moveTo(left, bottom)
                ctx.lineTo(left, cy)
                ctx.quadraticCurveTo(left, top, cx, top)
                ctx.quadraticCurveTo(right, top, right, cy)
                ctx.lineTo(right, bottom)
                ctx.closePath()
                break
            case "semi":
                ctx.moveTo(left, bottom)
                ctx.lineTo(left, cy)
                ctx.arc(cx, cy, Math.max(0, (right-left)/2), Math.PI, 0, true)
                ctx.lineTo(right, bottom)
                ctx.closePath()
                break
            case "fan":
                ctx.moveTo(left, bottom)
                ctx.lineTo(left, top + (bottom-top)*0.22)
                ctx.quadraticCurveTo(cx, top - (bottom-top)*0.2, right, top + (bottom-top)*0.22)
                ctx.lineTo(right, bottom)
                ctx.quadraticCurveTo(cx, bottom - (bottom-top)*0.35, left, bottom)
                ctx.closePath()
                break
            case "pill":
                root.drawRoundedPolygon(ctx, [Qt.point(left, top), Qt.point(right, top), Qt.point(right, bottom), Qt.point(left, bottom)], Math.min((bottom-top)/2, Math.max(root.cornerRadius, (bottom-top)/2)))
                break
            case "square":
            default:
                root.drawRoundedPolygon(ctx, [Qt.point(left, top), Qt.point(right, top), Qt.point(right, bottom), Qt.point(left, bottom)], root.cornerRadius)
                break
            }

            ctx.fillStyle = root.color
            ctx.fill()
            if (root.strokeWidth > 0) {
                ctx.strokeStyle = root.strokeColor
                ctx.lineWidth = root.strokeWidth
                ctx.stroke()
            }
        }
    }

    onShapeChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onStrokeColorChanged: canvas.requestPaint()
    onStrokeWidthChanged: canvas.requestPaint()
    onCornerRadiusChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()
}

import QtQuick
import QtQuick.Shapes
import ".."

// A progress ring: a faint track and an arc that fills clockwise from 12.
Item {
    id: ring
    property real progress: 0
    property color color: Theme.sand
    property real thickness: 2
    implicitWidth: 14
    implicitHeight: 14

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.shade
            strokeWidth: ring.thickness
            fillColor: "transparent"
            PathAngleArc {
                centerX: ring.width / 2
                centerY: ring.height / 2
                radiusX: ring.width / 2 - ring.thickness / 2
                radiusY: ring.height / 2 - ring.thickness / 2
                startAngle: 0
                sweepAngle: 360
            }
        }
        ShapePath {
            strokeColor: ring.color
            strokeWidth: ring.thickness
            capStyle: ShapePath.RoundCap
            fillColor: "transparent"
            PathAngleArc {
                centerX: ring.width / 2
                centerY: ring.height / 2
                radiusX: ring.width / 2 - ring.thickness / 2
                radiusY: ring.height / 2 - ring.thickness / 2
                startAngle: -90
                sweepAngle: 360 * Math.max(0.001, Math.min(1, ring.progress))
            }
        }
    }
}

import QtQuick
import QtQuick.Shapes

// Un portal tumbado: azul el de entrada, naranja el de salida
Item {
    id: portal
    property color tono: "#27a7ff"
    property real abierto: 0
    width: 132
    height: 20
    visible: abierto > 0
    scale: abierto
    Repeater {
        model: 3
        Rectangle {  // resplandor
            required property int index
            anchors.centerIn: parent
            width: portal.width + 6 + index * 7
            height: portal.height + 5 + index * 6
            radius: height / 2
            color: portal.tono
            opacity: 0.2 - index * 0.05
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: portal.tono
            strokeWidth: 3.5
            fillGradient: RadialGradient {
                centerX: portal.width / 2; centerY: portal.height / 2
                focalX: centerX; focalY: centerY
                centerRadius: portal.width / 2
                GradientStop { position: 0; color: "#05070a" }
                GradientStop { position: 0.75; color: Qt.darker(portal.tono, 4) }
                GradientStop { position: 1; color: Qt.lighter(portal.tono, 1.35) }
            }
            PathAngleArc { centerX: portal.width / 2; centerY: portal.height / 2; radiusX: portal.width / 2; radiusY: portal.height / 2; startAngle: 0; sweepAngle: 360 }
        }
    }
}

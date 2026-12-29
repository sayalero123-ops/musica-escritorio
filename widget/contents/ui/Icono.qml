import QtQuick
import org.kde.kirigami as Kirigami

// Botón redondo con un icono de un color
MouseArea {
    id: boton
    property alias icono: dibujo.source
    property string nombre
    property color color: Kirigami.Theme.textColor
    property color acento: Kirigami.Theme.highlightColor
    property int tam: 18
    property color relleno: "transparent"

    width: 30
    height: 30
    hoverEnabled: true
    opacity: enabled ? 1 : 0.35
    cursorShape: Qt.PointingHandCursor
    Accessible.role: Accessible.Button
    Accessible.name: nombre

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: boton.relleno.a > 0 ? Qt.alpha(boton.relleno, boton.containsMouse ? 1 : 0.9) : Qt.alpha(boton.acento, boton.containsMouse ? 0.35 : 0)
        Behavior on color { ColorAnimation { duration: 120 } }
    }
    Kirigami.Icon {
        id: dibujo
        anchors.centerIn: parent
        width: boton.tam
        height: boton.tam
        roundToIconSize: false
        isMask: true
        color: boton.color
        scale: boton.pressed ? 0.85 : 1
    }
}

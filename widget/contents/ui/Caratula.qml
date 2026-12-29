import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami

Rectangle {
    id: hueco
    property alias foto: imagen.source
    readonly property bool cargada: imagen.status === Image.Ready
    property string icono: "emblem-music-symbolic"
    color: Qt.alpha(Kirigami.Theme.textColor, 0.1)

    Kirigami.Icon {
        anchors.centerIn: parent
        width: Math.round(parent.width * 0.5)
        height: width
        roundToIconSize: false
        visible: imagen.status !== Image.Ready
        source: hueco.icono
        isMask: true
        color: Kirigami.Theme.textColor
    }
    Image {
        id: imagen
        anchors.fill: parent
        sourceSize.height: hueco.height * 2
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
        layer.enabled: true
    }
    Rectangle { id: mascara; anchors.fill: parent; radius: hueco.radius; visible: false; layer.enabled: true }
    MultiEffect {
        anchors.fill: parent
        visible: imagen.status === Image.Ready
        source: imagen
        maskEnabled: true
        maskSource: mascara
        maskThresholdMin: 0.5  // con el corte a la mitad y suavizado, las esquinas no salen a escalones
        maskSpreadAtMin: 1
    }
}

import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell

// Los controles bajo el cuadro del centro, para cuando no está la torreta. Sin canción se encogen en un botón con una nota
Window {
    id: mandos

    property bool activo: false
    property bool hay: false            // hay canción
    property real ancho: hay ? 1 : 0    // 0: botón, 1: barra
    Behavior on ancho { NumberAnimation { duration: 380; easing.type: Easing.InOutCubic } }
    signal nota()
    property string titulo
    property string artista
    property bool sonando: false
    property bool guardable: false
    property real avance: 0
    property real duracion: 0           // en microsegundos
    property string aviso
    signal orden(string que)
    signal irA(real parte)

    readonly property color claro: Qt.tint(Kirigami.Theme.highlightColor, Qt.alpha(Kirigami.Theme.textColor, 0.55))
    property real eligiendo: -1
    readonly property real parte: eligiendo >= 0 ? eligiendo : avance
    function reloj(us) {
        const s = Math.max(0, Math.floor(us / 1000000))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }

    transientParent: null
    flags: Qt.FramelessWindowHint
    color: "transparent"
    width: hay || ancho > 0 ? 560 : 60  // encogida no tapa clics del escritorio
    height: 84
    visible: activo || todo.opacity > 0
    LayerShell.Window.scope: "local-musica-mandos"
    LayerShell.Window.layer: LayerShell.Window.LayerBottom
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop
    LayerShell.Window.margins.top: Math.min(Screen.height / 2 + 378, Screen.height - height - 70)
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    // Al suspender o cambiar de consola el sistema cierra la ventana
    property Timer vigia: Timer {
        interval: 1500
        repeat: true
        running: mandos.activo && !mandos.visible
        onTriggered: if (Qt.application.screens.some(p => p.width > 0 && p.name !== "")) {
            mandos.visible = false
            mandos.visible = Qt.binding(() => mandos.activo || todo.opacity > 0)
        }
    }

    Rectangle {
        id: todo
        anchors.centerIn: parent
        width: 60 + 500 * mandos.ancho
        height: 60 + 24 * mandos.ancho
        radius: 30 - 8 * mandos.ancho
        clip: true
        opacity: mandos.activo ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 350 } }
        border.color: Qt.alpha(mandos.claro, 0.4)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.alpha(Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.highlightColor, 0.3)), 0.62) }
            GradientStop { position: 1; color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.55) }
        }
        Rectangle {  // brillo del borde de arriba; en el botón parecería un corte
            opacity: mandos.ancho
            anchors { top: parent.top; topMargin: 1; horizontalCenter: parent.horizontalCenter }
            width: parent.width - 60 + 30 * (1 - mandos.ancho)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(Kirigami.Theme.textColor, 0.55) }
                GradientStop { position: 1; color: "transparent" }
            }
        }

        Icono {
            anchors.fill: parent
            visible: opacity > 0
            opacity: Math.max(0, 1 - mandos.ancho * 2.5)
            enabled: !mandos.hay
            nombre: "Poner música"
            onClicked: mandos.nota()
            Shape {  // la nota: las de los temas de iconos son muy finas
                anchors.centerIn: parent
                width: 24
                height: 24
                scale: parent.pressed ? 1.05 : 1.2
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: mandos.claro
                    fillRule: ShapePath.WindingFill
                    PathSvg { path: "M8.5 5.2 L20 2.6 V16.4 H17.6 V8.2 L10.9 9.7 V19 H8.5 Z M3.6 18.9 a3.7 2.9 0 1 1 7.4 0 a3.7 2.9 0 1 1 -7.4 0 Z M12.7 16.4 a3.7 2.9 0 1 1 7.4 0 a3.7 2.9 0 1 1 -7.4 0 Z" }
                }
            }
        }

        Item {
            id: barra
            anchors.centerIn: parent
            width: 560
            height: 84
            visible: opacity > 0
            enabled: mandos.hay
            opacity: Math.max(0, mandos.ancho * 2.5 - 1.5)

            Column {
                anchors { left: parent.left; leftMargin: 24; right: botones.left; rightMargin: 14; verticalCenter: botones.verticalCenter }
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: mandos.titulo; color: Kirigami.Theme.textColor; font.pixelSize: 15; font.bold: true }
                Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: mandos.aviso || mandos.artista; color: Qt.alpha(Kirigami.Theme.textColor, 0.75); font.pixelSize: 12 }
            }
            Row {
                id: botones
                anchors.horizontalCenter: parent.horizontalCenter
                y: 10
                spacing: 8
                Icono { anchors.verticalCenter: parent.verticalCenter; tam: 20; icono: "media-skip-backward-symbolic"; nombre: "Anterior"; onClicked: mandos.orden("Previous") }
                Icono {
                    width: 42
                    height: 42
                    tam: 22
                    relleno: mandos.claro
                    color: Kirigami.Theme.backgroundColor
                    icono: mandos.sonando ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                    nombre: "Reproducir o pausar"
                    onClicked: mandos.orden("PlayPause")
                }
                Icono { anchors.verticalCenter: parent.verticalCenter; tam: 20; icono: "media-skip-forward-symbolic"; nombre: "Siguiente"; onClicked: mandos.orden("Next") }
            }
            Row {
                anchors { right: parent.right; rightMargin: 22; verticalCenter: botones.verticalCenter }
                spacing: 8
                Text { anchors.verticalCenter: parent.verticalCenter; visible: mandos.duracion > 0; text: mandos.reloj(mandos.parte * mandos.duracion) + " / " + mandos.reloj(mandos.duracion); color: Qt.alpha(Kirigami.Theme.textColor, 0.75); font.pixelSize: 12 }
                Icono { anchors.verticalCenter: parent.verticalCenter; visible: mandos.guardable; tam: 16; icono: "bookmark-new-symbolic"; nombre: "Guardar en la lista Guardadas"; onClicked: mandos.orden("guardar") }
            }

            Rectangle {
                id: carril
                anchors { left: parent.left; right: parent.right; leftMargin: 24; rightMargin: 24; bottom: parent.bottom; bottomMargin: 14 }
                height: 6
                radius: 3
                visible: mandos.duracion > 0
                color: Qt.alpha(Kirigami.Theme.textColor, 0.22)
                Rectangle { width: Math.max(6, parent.width * mandos.parte); height: 6; radius: 3; color: mandos.claro }
                Rectangle {
                    x: parent.width * mandos.parte - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 13
                    height: 13
                    radius: 6.5
                    color: Kirigami.Theme.textColor
                    scale: tira.pressed ? 1.3 : tira.containsMouse ? 1.1 : 0.85
                    Behavior on scale { NumberAnimation { duration: 100 } }
                }
            }
            MouseArea {
                id: tira
                readonly property int margen: 8
                enabled: carril.visible
                x: carril.x - margen
                y: carril.y - 9
                width: carril.width + margen * 2
                height: 24
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.Slider
                Accessible.name: "Por dónde va la canción"
                function lugar(x) { return Math.max(0, Math.min(1, (x - margen) / carril.width)) }
                onPressed: raton => mandos.eligiendo = lugar(raton.x)
                onPositionChanged: raton => { if (pressed) mandos.eligiendo = lugar(raton.x) }
                onReleased: { mandos.irA(mandos.eligiendo); mandos.eligiendo = -1 }
                onCanceled: mandos.eligiendo = -1
            }
        }
    }
}

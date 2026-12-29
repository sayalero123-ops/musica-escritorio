import QtQuick
import QtQuick.Effects
import QtQuick.Window
import org.kde.kirigami as Kirigami
import org.kde.layershell as LayerShell
import org.kde.plasma.workspace.dbus as DBus

// Cuadrado redondeado de barras en el centro del escritorio, detrás de las ventanas y sin estorbar a los clics
Window {
    id: circulo

    property bool activo: false
    property string foto
    property bool cubo: false        // con la torreta fuera, la carátula ya la lleva ella
    property var niveles: []
    property bool haOido: false
    property bool midiendo: false
    onMidiendoChanged: if (!midiendo) niveles = []
    readonly property int medidas: 36
    readonly property real radio: 180
    readonly property real esquina: 70

    // Punto y ángulo a t (0–1) del contorno, desde el centro de abajo y en el sentido del reloj
    function borde(t) {
        const r = esquina + 8, m = radio + 8 - r, arco = Math.PI * r / 2
        let d = t * (8 * m + 4 * arco) + m
        const lado = Math.floor(d / (2 * m + arco))
        d -= lado * (2 * m + arco)
        const g = Math.max(0, d - 2 * m) / r  // lo que ha girado ya en la esquina
        const px = Math.min(d, 2 * m) - m + r * Math.sin(g), py = -m - r * Math.cos(g)  // como si fuera el lado de arriba
        const a = (lado + 2) * Math.PI / 2
        return { x: px * Math.cos(a) - py * Math.sin(a), y: px * Math.sin(a) + py * Math.cos(a), giro: (a + g) * 180 / Math.PI }
    }
    readonly property real golpe: ((niveles[0] ?? 0) + (niveles[1] ?? 0) + (niveles[2] ?? 0) + (niveles[3] ?? 0)) / 400

    // El acento, aclarado con el color del texto: solo, se perdía sobre los fondos de su mismo tono
    readonly property color claro: Qt.tint(Kirigami.Theme.highlightColor, Qt.alpha(Kirigami.Theme.textColor, 0.55))

    transientParent: null
    flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput
    color: "transparent"
    width: 780
    height: 780
    visible: activo || todo.opacity > 0

    LayerShell.Window.scope: "local-musica-circulo"
    LayerShell.Window.layer: LayerShell.Window.LayerBottom
    LayerShell.Window.anchors: LayerShell.Window.AnchorNone
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

    onActivoChanged: if (!activo) niveles = []
    property DBus.SignalWatcher oyente: DBus.SignalWatcher {
        enabled: circulo.activo
        busType: DBus.BusType.Session
        service: "es.saya.Barras"
        path: "/barras"
        iface: "es.saya.Barras"
        function dbusniveles(t) { if (circulo.midiendo) { circulo.niveles = String(t).split(";").map(Number); circulo.haOido = true } }
    }
    // Al suspender o cambiar de consola el sistema cierra la ventana
    property Timer vigia: Timer {
        interval: 1500
        repeat: true
        running: circulo.activo && !circulo.visible
        onTriggered: if (Qt.application.screens.some(p => p.width > 0 && p.name !== "")) {
            circulo.visible = false
            circulo.visible = Qt.binding(() => circulo.activo || todo.opacity > 0)
        }
    }

    Item {
        id: todo
        anchors.fill: parent
        opacity: circulo.activo ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 500 } }

        Rectangle {
            anchors.centerIn: parent
            width: circulo.radio * 2 - 8
            height: width
            radius: circulo.esquina
            scale: circulo.cubo ? 1 : 1 + circulo.golpe * 0.06
            color: Qt.alpha(Kirigami.Theme.backgroundColor, circulo.cubo ? 0 : 0.55)
            border.width: circulo.cubo ? 0 : 2
            border.color: Qt.alpha(circulo.claro, 0.5 + circulo.golpe * 0.5)
            Caratula {
                anchors.centerIn: parent
                width: circulo.radio * 2 - 28
                height: width
                radius: circulo.esquina - 10
                foto: circulo.foto
                opacity: circulo.cubo ? 0 : 1
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
            }
            Item {  // el cubo de compañía: quieto, llena el cuadro, y lo que era rosa va con la skin
                anchors.fill: parent
                opacity: circulo.cubo ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
                Image { anchors.fill: parent; source: "companion.webp"; mipmap: true }
                MultiEffect {
                    anchors.fill: parent
                    source: Image { width: 352; height: 352; source: "companion-color.webp"; mipmap: true }
                    autoPaddingEnabled: false
                    colorization: 1
                    colorizationColor: circulo.claro
                }
            }
        }
        Repeater {
            // Simétrico: los graves abajo y los agudos arriba
            model: circulo.medidas * 2
            Item {
                required property int index
                readonly property int n: index < circulo.medidas ? index : circulo.medidas * 2 - 1 - index
                readonly property real nivel: (circulo.niveles[n] ?? 0) / 100
                readonly property var sitio: circulo.borde((index + 0.5) / (circulo.medidas * 2))
                x: circulo.width / 2 + sitio.x
                y: circulo.height / 2 + sitio.y
                rotation: sitio.giro
                Rectangle {
                    x: -4.5
                    width: 9
                    height: 9 + Math.round(parent.nivel * 175)
                    y: -height
                    radius: 4.5
                    antialiasing: true
                    color: circulo.claro
                    opacity: 0.85
                }
            }
        }
    }
}

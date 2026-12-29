import QtQuick
import QtQuick.Window
import org.kde.layershell as LayerShell

// La torreta de Portal 2 que saca GLaDOS cuando pincha. Dos ventanas: la fija, del tamaño justo, y otra a
// pantalla completa solo mientras se arrastra. Mover la fija con el ratón encima la haría temblar
QtObject {
    id: torreta

    property var piel
    property bool activa: false
    property bool encima: false
    property int izquierda
    property int abajo
    property string titulo
    property string artista
    property string foto
    property bool sonando: false
    property real avance: 0
    property real duracion: 0           // en microsegundos
    property string aviso
    property var letra: []              // [[ms, texto], …]
    property real ms: 0
    property bool tapado: false         // hay algo a pantalla completa: ni se mueve
    property bool letraAbierta: false
    property bool buscandoLetra: false
    readonly property bool letraArriba: abajo < 178  // no cabe debajo
    signal alternarLetra()
    signal habla(string que)
    signal orden(string que)
    signal tocada()
    signal irA(real parte)
    signal movida(int izquierda, int abajo)
    signal fijar()

    readonly property int abierta: 20   // última imagen de abrirse
    readonly property int ultima: 84
    property int cuadro: 0
    property int paso: 1
    readonly property bool canta: activa && sonando

    // Al irse se pliega deprisa mientras se desvanece: lo mismo que tarda GLaDOS en esconderse
    property real presencia: activa ? 1 : 0
    Behavior on presencia { NumberAnimation { duration: 280 } }
    readonly property bool presente: activa || presencia > 0
    onPresenteChanged: if (!presente) cuadro = 0

    // Se tambalea según lo deprisa que la mueven, y vuelve a su sitio como un muelle
    property real balanceo: 0
    property real empuje: 0
    property bool volcada: false
    property Timer muelle: Timer {
        interval: 16
        repeat: true
        running: torreta.arrastrando || torreta.balanceo !== 0
        property real antesX: 0
        property real vel: 0
        onRunningChanged: { antesX = torreta.vuelaX; vel = 0 }
        onTriggered: {
            const v = torreta.arrastrando && torreta.tapada ? torreta.vuelaX - antesX : 0
            antesX = torreta.vuelaX
            torreta.empuje = torreta.empuje * 0.8 + v * 0.2
            const meta = Math.max(-22, Math.min(22, -torreta.empuje * 1.1))
            vel = (vel + (meta - torreta.balanceo) * 0.09) * 0.88
            torreta.balanceo += vel
            if (Math.abs(torreta.balanceo) > 17 && !torreta.volcada) { torreta.volcada = true; torreta.habla("volcar") }
            if (!torreta.arrastrando && Math.abs(torreta.balanceo) < 0.15 && Math.abs(vel) < 0.05) { torreta.balanceo = 0; torreta.empuje = 0; torreta.volcada = false }
        }
    }
    onArrastrandoChanged: if (arrastrando) habla("coger")
    property Timer olvidada: Timer {  // «¿Sigues ahí?»
        interval: 120000
        running: torreta.activa && !torreta.sonando && torreta.titulo !== ""
        onTriggered: torreta.habla("pausa")
    }

    property bool arrastrando: false
    property bool tapada: false         // la que vuela ya se ve: se esconde la fija
    property real vuelaX: 0
    property real vuelaY: 0

    property Timer animacion: Timer {
        readonly property bool cantando: torreta.canta && torreta.cuadro >= torreta.abierta
        interval: cantando ? 66 : 33
        repeat: true
        running: fija.visible && !(torreta.tapado && torreta.activa) && (torreta.canta || torreta.cuadro > 0)
        onTriggered: {
            if (cantando) {  // de ida y vuelta, para que no dé saltos
                if (torreta.cuadro >= torreta.ultima) torreta.paso = -1
                else if (torreta.cuadro <= torreta.abierta + 1) torreta.paso = 1
                torreta.cuadro += torreta.paso
            } else if (!torreta.activa) torreta.cuadro = Math.max(0, Math.min(torreta.cuadro, torreta.abierta) - 3)
            else if (torreta.canta) torreta.cuadro++
            else torreta.cuadro = torreta.cuadro > torreta.abierta ? Math.max(torreta.abierta, torreta.cuadro - 4) : torreta.cuadro - 1
        }
    }

    // Al suspender o cambiar de consola el sistema cierra la ventana: se reabre cuando vuelve la pantalla
    function revivir() {
        if (!presente || !Qt.application.screens.some(p => p.width > 0 && p.name !== "")) return
        fija.visible = false
        fija.visible = Qt.binding(() => torreta.presente)
    }
    property Timer vigia: Timer { interval: 1000; repeat: true; running: torreta.presente && !fija.visible; onTriggered: torreta.revivir() }
    property Timer pantallaNueva: Timer { interval: 1500; onTriggered: torreta.revivir() }
    property Connections pantallas: Connections {
        target: Qt.application
        function onScreensChanged() { torreta.pantallaNueva.restart() }
    }

    function soltar() {
        izquierda = Math.round(vuelaX)
        abajo = Math.round(vuelo.height - vuelaY - dibujo.height)
        movida(izquierda, abajo)
        posarse.restart()  // la fija llega a su sitio escondida, y entonces se cambian
    }
    property Timer posarse: Timer {
        interval: 120
        onTriggered: { torreta.tapada = false; retirar.restart() }
    }
    property Timer retirar: Timer { interval: 60; onTriggered: torreta.arrastrando = false }

    property Window fija: Window {
        id: fija
        transientParent: null
        flags: Qt.FramelessWindowHint
        color: "transparent"
        // Sin canción solo ocupa la torreta, para no tapar el escritorio
        width: dibujo.enUso ? dibujo.width : dibujo.anchoTorreta
        height: dibujo.height + dibujo.sobraArriba + dibujo.sobraAbajo
        visible: torreta.presente
        readonly property int desde: Math.max(0, Math.min(torreta.izquierda, Screen.width - dibujo.width))  // que quepa entera

        LayerShell.Window.scope: "local-musica"
        LayerShell.Window.layer: torreta.encima ? LayerShell.Window.LayerTop : LayerShell.Window.LayerBottom
        LayerShell.Window.anchors: LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorBottom
        LayerShell.Window.margins.left: desde
        LayerShell.Window.margins.bottom: Math.max(0, torreta.abajo - dibujo.sobraAbajo)
        LayerShell.Window.exclusionZone: 0
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone

        MouseArea {
            // Debajo de los botones: se arrastra desde la torreta o la tarjeta; un clic en la torreta pone o pausa
            id: asa
            anchors.fill: parent
            property point origen
            property bool movido: false
            cursorShape: pressed && movido ? Qt.ClosedHandCursor : mouseX < dibujo.anchoTorreta ? Qt.PointingHandCursor : Qt.OpenHandCursor
            hoverEnabled: true
            enabled: !torreta.posarse.running && !torreta.retirar.running
            onPressed: raton => { origen = Qt.point(raton.x, raton.y); movido = false }
            onPositionChanged: raton => {
                if (!pressed) return
                const dx = raton.x - origen.x, dy = raton.y - origen.y
                if (!movido) {
                    if (Math.hypot(dx, dy) < 6) return
                    movido = true
                    torreta.arrastrando = true
                }
                if (vuelo.width < 500) return  // aún no tiene su tamaño
                torreta.vuelaX = Math.max(0, Math.min(vuelo.width - fija.width, fija.desde + dx))
                torreta.vuelaY = Math.max(0, Math.min(vuelo.height - dibujo.height, vuelo.height - torreta.abajo - dibujo.height + dy))
            }
            onReleased: raton => {
                if (movido && torreta.tapada) torreta.soltar()
                else if (movido) torreta.arrastrando = false
                else if (raton.x < dibujo.anchoTorreta) torreta.tocada()
            }
            onCanceled: { torreta.tapada = false; torreta.arrastrando = false }
        }
        Escena {
            id: dibujo
            y: sobraArriba
            datos: torreta
            opacity: torreta.tapada ? 0 : torreta.presencia
            onOrden: que => torreta.orden(que)
            onIrA: parte => torreta.irA(parte)
            onFijar: torreta.fijar()
            onAlternarLetra: torreta.alternarLetra()
        }
    }

    property Window vuelo: Window {
        id: vuelo
        transientParent: null
        flags: Qt.FramelessWindowHint | Qt.WindowTransparentForInput
        color: "transparent"
        visible: torreta.arrastrando
        LayerShell.Window.scope: "local-musica-vuelo"
        LayerShell.Window.layer: LayerShell.Window.LayerTop
        LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
        LayerShell.Window.exclusionZone: 0
        LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
        property int pintadas: 0
        onVisibleChanged: pintadas = 0
        onFrameSwapped: if (torreta.arrastrando && !torreta.tapada && width > 500 && !torreta.retirar.running && ++pintadas > 1) torreta.tapada = true

        Escena {
            datos: torreta
            enabled: false
            x: torreta.vuelaX
            y: torreta.vuelaY
            visible: vuelo.width > 500
        }
        onHeightChanged: if (torreta.arrastrando && !torreta.tapada && height > 500) {
            torreta.vuelaX = fija.desde
            torreta.vuelaY = height - torreta.abajo - dibujo.height
        }
    }
}

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controles
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.private.mpris as Mpris

PlasmoidItem {
    id: root

    property var jugador: null
    readonly property string titulo: jugador?.track ?? ""
    readonly property string artista: jugador?.artist ?? ""
    // Metrolist da la carátula en tamaño original, de varios megas
    readonly property string foto: (jugador?.artUrl ?? "").replace(/=s0$/, "=s240")
    readonly property bool sonando: titulo !== "" && jugador?.playbackStatus === Mpris.PlaybackStatus.Playing
    property real avance: 0

    property var oido: null
    // Lo que suena, de cualquier programa. Entre canción y canción hay un hueco: no se da por callado hasta pasado un segundo
    property var ultimo: null
    Timer { id: callado; interval: 1200; onTriggered: root.oido = null }
    Timer { interval: 60000; running: root.oido === null && root.ultimo !== null && !root.torretaFuera; onTriggered: root.ultimo = null }

    readonly property bool torretaFuera: Plasmoid.configuration.torreta
    readonly property rect pantalla: Plasmoid.containment.screenGeometry
    property Tapado tapado: Tapado { pantalla: root.pantalla }
    readonly property bool barrasTapadas: tapado.cubre(pantalla.width / 2 - 270, pantalla.height / 2 - 270, 540, 540)
    readonly property bool torretaTapada: tapado.completa || (Plasmoid.configuration.encima ? tapado.bloqueada
        : tapado.cubre(Plasmoid.configuration.izquierda, pantalla.height - Plasmoid.configuration.abajo - 231, 604, 231))
    readonly property bool mandosTapados: tapado.cubre(pantalla.width / 2 - 280, Math.min(pantalla.height / 2 + 378, pantalla.height - 154), 560, 84)

    readonly property bool circular: oido !== null && Plasmoid.configuration.circulo && !barrasTapadas
    onCircularChanged: medir()
    Timer {  // si el medidor se ha caído, o no llegó a arrancar por pausar y seguir deprisa, se levanta
        interval: 6000
        repeat: true
        running: root.circular
        onTriggered: { if (!root.circulo.haOido) root.medir(); root.circulo.haOido = false }
    }
    function medir() {  // flock: las órdenes de arrancar y parar van de una en una, y manda la última
        ejecutar.connectSource((circular
            ? 'flock "$XDG_RUNTIME_DIR/musica-barras" sh -c \'systemctl --user is-active -q musica-barras || systemd-run --user --quiet --collect --unit=musica-barras "$HOME/Proyectos/musica-escritorio/barras.py"\''
            : 'flock "$XDG_RUNTIME_DIR/musica-barras" systemctl --user stop musica-barras 2>/dev/null') + `; echo '{}' # ${++numero}`)
    }
    property Circulo circulo: Circulo {
        // En pausa sigue la carátula, sin barras, mientras estén los controles
        activo: root.circular || (Plasmoid.configuration.circulo && !root.barrasTapadas && root.mandos.activo && root.mandos.hay)
        midiendo: root.circular
        cubo: root.torretaFuera && (root.oido ?? root.ultimo) === root.jugador
        foto: ((root.oido ?? root.ultimo)?.artUrl ?? "").replace(/=s0$/, "=s480")
    }
    property Piel piel: Piel {}
    // La canción ya se ve en los controles o en la torreta: la barra no la repite
    readonly property bool repetida: torretaFuera ? !torretaTapada : mandos.activo && mandos.hay && ultimo === jugador && !mandosTapados
    property Mandos mandos: Mandos {
        piel: root.piel
        activo: !root.torretaFuera && Plasmoid.configuration.mandos
        hay: (root.ultimo?.track ?? "") !== ""
        onNota: { if (root.titulo !== "") root.jugador.Play(); else root.enfocar() }  // sigue con lo que hubiera a medias o abre el buscador
        titulo: root.ultimo?.track ?? ""
        artista: root.ultimo?.artist ?? ""
        sonando: root.oido !== null && root.oido === root.ultimo
        guardable: root.ultimo !== null && root.ultimo === root.jugador
        avance: root.avanceUltimo
        duracion: root.ultimo?.length ?? 0
        aviso: guardable ? root.aviso : ""
        onOrden: que => { if (que === "guardar") root.mandar(que); else if (root.ultimo) root.ultimo[que]() }
        onIrA: parte => { root.ultimo.position = parte * root.ultimo.length; root.avanceUltimo = parte }
    }
    property real avanceUltimo: 0
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.mandos.activo && root.mandos.hay && !root.mandosTapados
        onTriggered: { root.ultimo.updatePosition(); root.medirUltimo() }  // en pausa no avisa de la posición
    }
    Connections {
        target: root.ultimo
        function onPositionChanged() { root.medirUltimo() }
    }
    function medirUltimo() { avanceUltimo = ultimo?.length > 0 ? Math.min(1, ultimo.position / ultimo.length) : 0 }

    // Primero tus listas que coinciden, al momento; debajo, las canciones de la búsqueda
    property string consulta: ""
    property var canciones: []
    property var misListas: []
    readonly property var coinciden: {
        const q = llano(consulta)
        if (q.length < 2) return []
        return misListas.map(p => ({ p: p, n: llano(p.name) })).filter(o => o.n.startsWith(q) || o.n.includes(" " + q))
            .sort((a, b) => a.n.length - b.n.length).slice(0, 3).map(o => o.p)
    }
    readonly property var resultados: coinciden.concat(canciones)
    function llano(t) { return t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f\ufe0f]/g, "").trim() }
    function leerListas() { pedir("listas", undefined, r => { if (Array.isArray(r)) misListas = r }) }
    property int elegido: 0
    property bool buscando: false
    property string aviso: ""
    property bool oculto: false
    property bool cambiando: false

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    signal enfocar()
    signal cerrarBusqueda()

    Mpris.Mpris2Model { id: mpris }
    function buscarJugador() {  // por si se ha ido uno y queda otro abierto
        for (let i = 0; i < reproductores.count && !jugador; i++) {
            const r = reproductores.objectAt(i)
            if (r?.mio) jugador = r.caja
        }
    }
    Instantiator {
        id: reproductores
        model: mpris
        delegate: QtObject {
            required property var model
            readonly property var caja: model.container
            // playerctld y el multiplexor de Plasma repiten el nombre del que suena: al irse ellos se perdía Metrolist
            readonly property bool espejo: model.isMultiplexer === true || caja?.objectName === "playerctld"
            readonly property bool mio: !espejo && model.identity === "Metrolist"
            onMioChanged: if (mio) root.jugador = caja
            Component.onCompleted: if (mio) root.jugador = caja
            Component.onDestruction: {
                if (espejo) return
                if (root.jugador === caja) { root.jugador = null; Qt.callLater(root.buscarJugador) }
                if (root.oido === caja) root.oido = null
                if (root.ultimo === caja) root.ultimo = null
            }
            // Cualquier programa que suene (Metrolist, el navegador…) mueve el círculo
            readonly property bool suena: !espejo && caja?.playbackStatus === Mpris.PlaybackStatus.Playing
            onSuenaChanged: {
                if (suena) { callado.stop(); root.oido = caja; root.ultimo = caja }
                else if (root.oido === caja) callado.restart()
            }
        }
    }
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.titulo !== "" && root.torretaFuera && !root.torretaTapada
        onTriggered: { root.jugador.updatePosition(); root.medirAvance() }  // contesta luego, con onPositionChanged; en pausa no avisa
    }

    // De cada canción: si está vetada se salta, y con el cajón abierto se pide la letra
    property var letra: []
    property bool buscandoLetra: false
    property real ms: 0
    property real msDe: 0
    property real msCuando: 0
    readonly property bool quiereLetra: Plasmoid.configuration.torreta && Plasmoid.configuration.letraAbierta
    readonly property string cancion: titulo && jugador?.length > 0 ? titulo + "|" + artista + "|" + Math.round(jugador.length / 1000000) : ""
    onCancionChanged: { letra = []; buscandoLetra = quiereLetra; mirarCancion.restart() }
    onQuiereLetraChanged: { buscandoLetra = quiereLetra; if (quiereLetra) mirarCancion.restart(); else quitarLetra.restart() }
    Timer { id: quitarLetra; interval: 400; onTriggered: if (!root.quiereLetra) root.letra = [] }  // cuando ya se ha cerrado
    Timer {
        id: mirarCancion
        interval: 500
        onTriggered: {
            const cual = root.cancion
            if (!cual) return
            root.pedir("cancion", JSON.stringify({ title: root.titulo, artists: root.artista, segundos: Math.round(root.jugador.length / 1000000), letra: root.quiereLetra }), r => {
                if (cual !== root.cancion) return
                root.buscandoLetra = false
                if (r.error) return
                if (r.vetada) root.mandar("Next")
                else if (root.quiereLetra) { root.situar(); root.letra = r.letra ?? [] }
            })
        }
    }
    function medirAvance() { avance = jugador?.length > 0 ? Math.min(1, jugador.position / jugador.length) : 0 }
    function situar() { msDe = (jugador?.position ?? 0) / 1000; msCuando = Date.now(); ms = msDe }
    onSonandoChanged: situar()
    Timer {
        interval: 50
        repeat: true
        running: root.sonando && root.letra.length > 0 && !root.torretaTapada
        onTriggered: root.ms = root.msDe + Date.now() - root.msCuando
    }

    Connections {
        target: root.jugador
        function onPositionChanged() {
            root.situar()
            root.medirAvance()
        }
    }

    // Órdenes a «musica»; el texto va entre comillas simples y con las suyas escapadas
    property var pendientes: ({})
    property int numero: 0
    function pedir(orden, dato, alAcabar) {
        const arg = dato === undefined ? "" : " '" + String(dato).replace(/'/g, "'\\''") + "'"
        const linea = `"$HOME/.local/bin/musica" ${orden}${arg} # ${++numero}`
        pendientes[linea] = alAcabar ?? (() => {})
        ejecutar.connectSource(linea)
        return numero
    }
    P5Support.DataSource {
        id: ejecutar
        engine: "executable"
        onNewData: (linea, datos) => {
            disconnectSource(linea)
            const f = root.pendientes[linea]
            delete root.pendientes[linea]
            let r
            try { r = JSON.parse(datos.stdout) } catch (e) { r = { error: "«musica» no ha respondido" } }
            if (r?.error) root.avisar(r.error)
            if (f) f(r)
        }
    }
    function avisar(texto) { aviso = texto; quitarAviso.restart() }
    Timer { id: quitarAviso; interval: 4000; onTriggered: root.aviso = "" }

    property int ultimaBusqueda: 0
    function buscar(texto) {
        buscando = true
        const n = pedir("buscar", texto, r => {
            if (n !== root.ultimaBusqueda) return  // ya hay otra más nueva
            root.buscando = false
            root.canciones = Array.isArray(r) ? r : []
            if (Array.isArray(r) && !root.resultados.length) root.avisar("Nada con ese nombre")
        })
        ultimaBusqueda = n
    }
    function poner(c, mezclar) {
        if (!c) return
        cerrarBusqueda()
        avisar("Poniendo " + (c.title ?? c.name) + "…")
        Plasmoid.configuration.escondida = false
        Plasmoid.configuration.torreta = false  // la torreta solo sale con lo que pone GLaDOS
        if (c.playlist_id) pedir("lista", (mezclar ? "mezclar " : "") + "id:" + c.playlist_id)
        else pedir("elegir", JSON.stringify({ video_id: c.video_id, title: c.title, artists: c.artists }))
    }
    function mandar(que) {
        if (que === "guardar") pedir("guardar", undefined, r => { if (!r.error) avisar("Guardada en «Guardadas»") })
        else if (jugador) jugador[que]()
    }
    function alternarExplicito() {
        if (cambiando) return
        cambiando = true
        pedir("explicito alternar", undefined, r => {
            cambiando = false
            if (r.error) { leerExplicito(); return }
            oculto = r.oculto
            avisar(oculto ? "Contenido explícito oculto" : "Contenido explícito permitido")
        })
    }
    function leerExplicito() { pedir("explicito", undefined, r => { if (!r.error) root.oculto = r.oculto }) }
    onJugadorChanged: if (!cambiando) leerExplicito()
    // Si se apagó el PC con la torreta fuera, quedó guardado: al arrancar no sale hasta que GLaDOS pinche
    property bool arrancada: false
    Component.onCompleted: {
        Plasmoid.configuration.torreta = false
        Plasmoid.configuration.escondida = false
        arrancada = true
        leerExplicito()
        medir()
    }

    Plasmoid.onActivated: enfocar()  // atajo de teclado

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Barras de música en el escritorio"
            icon.name: "view-media-equalizer"
            checkable: true
            checked: Plasmoid.configuration.circulo
            onTriggered: Plasmoid.configuration.circulo = !Plasmoid.configuration.circulo
        },
        PlasmaCore.Action {
            text: "Controles bajo las barras"
            icon.name: "media-playback-start"
            checkable: true
            checked: Plasmoid.configuration.mandos
            onTriggered: Plasmoid.configuration.mandos = !Plasmoid.configuration.mandos
        },
        PlasmaCore.Action {
            text: "Letra de la canción"
            icon.name: "view-media-lyrics"
            checkable: true
            checked: Plasmoid.configuration.letraAbierta
            onTriggered: Plasmoid.configuration.letraAbierta = !Plasmoid.configuration.letraAbierta
        },
        PlasmaCore.Action {
            text: "La torreta habla"
            icon.name: "audio-volume-high"
            checkable: true
            checked: Plasmoid.configuration.voces
            onTriggered: Plasmoid.configuration.voces = !Plasmoid.configuration.voces
        },
        PlasmaCore.Action {
            text: "Despedir a la torreta"
            icon.name: "emblem-music-symbolic"
            visible: Plasmoid.configuration.torreta
            onTriggered: Plasmoid.configuration.torreta = false
        },
        PlasmaCore.Action { text: "Abrir Metrolist"; icon.name: "window"; onTriggered: root.jugador ? root.jugador.Raise() : root.pedir("abrir") }
    ]

    // GLaDOS la saca al pinchar (musica pinchar --torreta). Se va sola sin canción o tras 5 minutos en pausa
    Timer {
        interval: root.titulo ? 300000 : 20000
        running: Plasmoid.configuration.torreta && !root.sonando && !root.cambiando
        onTriggered: Plasmoid.configuration.torreta = false
    }

    property Torreta torreta: Torreta {
        piel: root.piel
        activa: root.arrancada && Plasmoid.configuration.torreta
        encima: Plasmoid.configuration.encima
        izquierda: Plasmoid.configuration.izquierda
        abajo: Plasmoid.configuration.abajo
        titulo: root.titulo
        artista: root.artista
        foto: root.foto
        sonando: root.sonando
        avance: root.avance
        duracion: root.jugador?.length ?? 0
        aviso: root.aviso
        letra: root.letra
        letraAbierta: Plasmoid.configuration.letraAbierta
        buscandoLetra: root.buscandoLetra
        onAlternarLetra: Plasmoid.configuration.letraAbierta = !Plasmoid.configuration.letraAbierta
        ms: root.ms
        tapado: root.torretaTapada
        onHabla: que => { if (Plasmoid.configuration.voces) root.pedir("voz", que) }
        onOrden: que => root.mandar(que)
        onTocada: root.titulo ? root.mandar("PlayPause") : root.enfocar()
        onIrA: parte => { root.jugador.position = parte * root.jugador.length; root.avance = parte; root.situar() }
        onMovida: (x, y) => { Plasmoid.configuration.izquierda = x; Plasmoid.configuration.abajo = y }
        onFijar: Plasmoid.configuration.encima = !Plasmoid.configuration.encima
    }

    fullRepresentation: Item {
        id: vista
        Layout.minimumWidth: 400
        Layout.preferredWidth: 400
        Layout.maximumWidth: 400

        function soltar() {
            campo.text = ""
            campo.focus = false
            root.consulta = ""
            root.canciones = []
            root.elegido = 0
            root.ultimaBusqueda = 0
            root.buscando = false
            Plasmoid.status = PlasmaCore.Types.ActiveStatus
        }
        Connections {
            target: root
            function onEnfocar() {
                Plasmoid.status = PlasmaCore.Types.AcceptingInputStatus  // deja que la barra reciba el teclado
                campo.forceActiveFocus()
                root.leerListas()
            }
            function onCerrarBusqueda() { vista.soltar() }
        }

        RowLayout {
            anchors.fill: parent
            spacing: 6

            Rectangle {
                id: pastilla
                Layout.fillWidth: true
                Layout.preferredHeight: 24
                Layout.alignment: Qt.AlignVCenter
                radius: 10
                color: Qt.alpha(Kirigami.Theme.highlightColor, campo.activeFocus ? 0.3 : zona.hovered ? 0.2 : 0)
                border.width: campo.activeFocus ? 1 : 0
                border.color: Kirigami.Theme.highlightColor
                HoverHandler { id: zona }

                Caratula {
                    id: mini
                    x: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    radius: 4
                    foto: root.repetida ? "" : root.foto
                    icono: root.repetida || !root.titulo ? "search-symbolic" : "emblem-music-symbolic"
                }
                Controles.TextField {
                    id: campo
                    anchors { left: mini.right; right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                    height: 24
                    padding: 0
                    leftPadding: 8
                    verticalAlignment: TextInput.AlignVCenter
                    background: null
                    color: Kirigami.Theme.textColor
                    font.pixelSize: 13
                    maximumLength: 200
                    Accessible.name: "Buscar una canción"
                    onPressed: root.enfocar()
                    onTextEdited: { root.canciones = []; root.consulta = text; root.elegido = 0; root.ultimaBusqueda = 0; espera.restart() }
                    Keys.onReturnPressed: tecla => {  // Mayús+Intro: la lista, en aleatorio
                        if (tecla.modifiers & Qt.ShiftModifier && root.resultados.length) root.poner(root.resultados[root.elegido], true)
                        else tecla.accepted = false
                    }
                    onAccepted: {
                        if (root.resultados.length) root.poner(root.resultados[root.elegido])
                        else if (text.trim()) { espera.stop(); root.buscar(text.trim()) }
                    }
                    Keys.onEscapePressed: vista.soltar()
                    Keys.onDownPressed: root.elegido = Math.min(root.elegido + 1, root.resultados.length - 1)
                    Keys.onUpPressed: root.elegido = Math.max(root.elegido - 1, 0)
                    onActiveFocusChanged: if (!activeFocus) cierre.restart(); else cierre.stop()
                }
                Text {
                    anchors { fill: campo; leftMargin: 8 }
                    visible: !campo.text
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.aviso || (campo.activeFocus || !root.titulo || root.repetida ? "Escribe una canción o una lista…" : root.titulo + " — " + root.artista)
                    color: Qt.alpha(Kirigami.Theme.textColor, campo.activeFocus || !root.titulo || root.repetida ? 0.6 : 1)
                    font.pixelSize: 13
                }
                Timer { id: espera; interval: 700; onTriggered: if (campo.text.trim().length > 2) root.buscar(campo.text.trim()) }
                Timer { id: cierre; interval: 250; onTriggered: if (!campo.activeFocus) vista.soltar() }
            }
            Icono {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                tam: 16
                visible: root.titulo !== "" && !root.repetida
                icono: root.sonando ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                nombre: "Reproducir o pausar"
                onClicked: root.mandar("PlayPause")
            }
            MouseArea {
                id: explicito
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.role: Accessible.CheckBox
                Accessible.name: "Contenido explícito"
                Accessible.checked: !root.oculto
                onClicked: root.alternarExplicito()

                PlasmaCore.ToolTipArea {
                    anchors.fill: parent
                    mainText: root.oculto ? "Contenido explícito oculto" : "Contenido explícito permitido"
                    subText: root.sonando ? "Clic para cambiarlo; la música se corta unos 3 segundos" : "Clic para cambiarlo"
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    radius: 4
                    color: Qt.alpha(Kirigami.Theme.highlightColor, root.oculto ? 0 : 0.35)  // sin relleno: Panel Colorizer repinta la letra
                    border.width: 1
                    border.color: Kirigami.Theme.highlightColor
                    opacity: root.oculto ? 0.55 : 1
                    scale: explicito.pressed ? 0.88 : 1
                    Text {
                        anchors.centerIn: parent
                        text: "E"
                        font.pixelSize: 12
                        font.bold: true
                        color: Kirigami.Theme.textColor
                    }
                    Rectangle { visible: root.oculto; anchors.centerIn: parent; width: 23; height: 1.5; rotation: -45; color: Kirigami.Theme.highlightColor }
                    SequentialAnimation on opacity {
                        running: root.cambiando
                        loops: Animation.Infinite
                        alwaysRunToEnd: true
                        NumberAnimation { to: 0.25; duration: 350 }
                        NumberAnimation { to: 1; duration: 350 }
                    }
                }
            }
        }

        PlasmaCore.Dialog {
            visualParent: pastilla
            location: Plasmoid.location
            type: PlasmaCore.Dialog.Tooltip
            flags: Qt.WindowDoesNotAcceptFocus | Qt.ToolTip
            hideOnWindowDeactivate: false
            visible: campo.activeFocus && (root.resultados.length > 0 || root.buscando)
            mainItem: Column {
                width: 380
                Text {
                    visible: !root.resultados.length
                    padding: 10
                    text: "Buscando…"
                    color: Kirigami.Theme.textColor
                }
                Repeater {
                    model: root.resultados
                    Rectangle {
                        id: fila
                        required property var modelData
                        required property int index
                        readonly property bool esLista: modelData.playlist_id !== undefined
                        width: 380
                        height: 46
                        radius: 10
                        color: Qt.alpha(Kirigami.Theme.highlightColor, index === root.elegido ? 0.35 : 0)
                        Caratula { id: portada; x: 6; anchors.verticalCenter: parent.verticalCenter; width: 36; height: 36; radius: 6; foto: fila.modelData.foto ?? ""; icono: fila.esLista ? "view-media-playlist-symbolic" : "emblem-music-symbolic" }
                        Column {
                            anchors { left: portada.right; leftMargin: 10; right: dura.left; rightMargin: fila.esLista ? 34 : 8; verticalCenter: parent.verticalCenter }
                            Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: fila.modelData.title ?? fila.modelData.name; color: Kirigami.Theme.textColor; font.pixelSize: 13; font.bold: true }
                            Text { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: fila.esLista ? "Tu lista · " + fila.modelData.song_count + " canciones" : fila.modelData.artists; color: Qt.alpha(Kirigami.Theme.textColor, 0.7); font.pixelSize: 11 }
                        }
                        Text {
                            id: dura
                            readonly property int s: fila.modelData.duration_seconds ?? 0
                            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                            text: s ? Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") : ""
                            color: Qt.alpha(Kirigami.Theme.textColor, 0.6)
                            font.pixelSize: 11
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.elegido = fila.index
                            onPressed: root.poner(fila.modelData)
                        }
                        Icono {
                            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            visible: fila.esLista
                            icono: "media-playlist-shuffle-symbolic"
                            nombre: "Poner en aleatorio"
                            onPressed: root.poner(fila.modelData, true)
                        }
                    }
                }
            }
        }
    }
}

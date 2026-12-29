import QtQuick
import org.kde.kirigami as Kirigami
import "ojos.js" as Datos

// Lo que se ve: la torreta, su láser y la tarjeta. Se dibuja igual quieta que mientras se arrastra
Item {
    id: escena

    property var datos            // la Torreta: canción, avance y cuadro
    readonly property int anchoTorreta: 154
    readonly property int altoTorreta: 231
    readonly property bool hay: datos.titulo !== ""
    readonly property bool enUso: hay || tarjeta.opacity > 0
    // El ojo, contando con que la torreta puede estar inclinada sobre sus pies
    readonly property point ojo: {
        const g = datos.balanceo * Math.PI / 180, px = anchoTorreta / 2, py = altoTorreta - 12
        const dx = Datos.OJOS[datos.cuadro][0] * anchoTorreta - px, dy = Datos.OJOS[datos.cuadro][1] * altoTorreta - py
        return Qt.point(px + dx * Math.cos(g) - dy * Math.sin(g), py + dx * Math.sin(g) + dy * Math.cos(g))
    }
    // El cajón de la letra sale por debajo de la tarjeta o, si no cabe en la pantalla, por encima
    readonly property int altoLetra: 184
    property real cajon: hay && datos.letraAbierta ? 1 : 0
    Behavior on cajon { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    readonly property bool conLetra: cajon > 0 || (hay && datos.letraAbierta)
    readonly property int sobraArriba: conLetra && datos.letraArriba ? altoLetra - 10 : 0
    readonly property int sobraAbajo: conLetra && !datos.letraArriba ? 196 + 8 + altoLetra + 12 - altoTorreta : 10  // 10: la sombra
    readonly property alias zonaTarjeta: tarjeta
    property real eligiendo: -1  // de 0 a 1 mientras se arrastra la barra
    readonly property real parte: eligiendo >= 0 ? eligiendo : datos.avance
    signal orden(string que)
    signal irA(real parte)
    signal fijar()
    signal alternarLetra()

    width: 604
    height: altoTorreta

    function reloj(us) {
        const s = Math.max(0, Math.floor(us / 1000000))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }

    Item {
        id: tarjeta
        x: escena.hay ? 80 : 30
        y: 18
        width: 516
        height: 178
        opacity: escena.hay ? 1 : 0
        Behavior on x { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 220 } }

        readonly property int hueco: 132  // lo que ocupan la torreta y el cubo
        readonly property int radio: 24

        // Fondo con los colores de la skin
        Rectangle {
            anchors.fill: parent
            radius: tarjeta.radio
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.55)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.94) }
                GradientStop { position: 1; color: Qt.alpha(Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.highlightColor, 0.28)), 0.94) }
            }
        }

        CaratulaPortal {
            id: caratula
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; margins: 14 }
            width: height
            radius: 14
            foto: escena.datos.foto
            cancion: escena.datos.titulo + escena.datos.artista
        }

        Column {
            anchors { left: carril.left; right: carril.right; bottom: carril.top; bottomMargin: 13 }
            spacing: 1
            Text {
                width: parent.width
                elide: Text.ElideRight
                maximumLineCount: 1
                textFormat: Text.PlainText
                text: escena.datos.titulo
                color: Kirigami.Theme.textColor
                font.pixelSize: 18
                font.bold: true
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: escena.datos.aviso || escena.datos.artista
                color: Qt.alpha(Kirigami.Theme.textColor, escena.datos.aviso ? 1 : 0.75)
                font.pixelSize: 13
            }
        }

        // Barra de la canción: nace en la lente del cubo. Se pulsa o se arrastra; salta al soltar
        Rectangle {
            id: carril
            x: tarjeta.hueco
            y: Math.round(escena.altoTorreta * 0.451) - tarjeta.y - 3
            width: caratula.x - x - 18
            height: 7
            radius: 3.5
            color: Qt.alpha(Kirigami.Theme.textColor, 0.28)
            Rectangle {
                width: Math.max(parent.height, parent.width * escena.parte)
                height: parent.height
                radius: parent.radius
                color: "#ff4a3a"
            }
            Rectangle {
                x: parent.width * escena.parte - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: 15
                height: 15
                radius: 7.5
                scale: buscador.pressed ? 1.3 : buscador.containsMouse ? 1.15 : 1
                Behavior on scale { NumberAnimation { duration: 100 } }
                color: "#ffffff"
                border.width: 3
                border.color: "#ff4a3a"
            }
        }
        MouseArea {
            id: buscador
            readonly property int margen: 8
            x: carril.x - margen
            y: carril.y - 10
            width: carril.width + margen * 2
            height: 27
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            Accessible.role: Accessible.Slider
            Accessible.name: "Por dónde va la canción"
            function lugar(x) { return Math.max(0, Math.min(1, (x - margen) / carril.width)) }
            onPressed: raton => escena.eligiendo = lugar(raton.x)
            onPositionChanged: raton => { if (pressed) escena.eligiendo = lugar(raton.x) }
            onReleased: { escena.irA(escena.eligiendo); escena.eligiendo = -1 }
            onCanceled: escena.eligiendo = -1
        }
        Text {
            anchors { left: carril.left; top: carril.bottom; topMargin: 6 }
            text: escena.reloj(escena.parte * escena.datos.duracion)
            color: Qt.alpha(Kirigami.Theme.textColor, escena.eligiendo >= 0 ? 1 : 0.7)
            font.bold: escena.eligiendo >= 0
            font.pixelSize: 11
        }
        Text {
            anchors { right: carril.right; top: carril.bottom; topMargin: 6 }
            text: escena.reloj(escena.datos.duracion)
            color: Qt.alpha(Kirigami.Theme.textColor, 0.7)
            font.pixelSize: 11
        }

        Row {
            anchors { horizontalCenter: carril.horizontalCenter; bottom: parent.bottom; bottomMargin: 14 }
            spacing: 6
            Icono {
                anchors.verticalCenter: parent.verticalCenter
                tam: 16
                icono: "bookmark-new-symbolic"
                nombre: "Guardar en la lista Guardadas"
                onClicked: escena.orden("guardar")
            }
            Icono { anchors.verticalCenter: parent.verticalCenter; tam: 20; icono: "media-skip-backward-symbolic"; nombre: "Anterior"; onClicked: escena.orden("Previous") }
            Icono {
                width: 42
                height: 42
                tam: 22
                relleno: Kirigami.Theme.textColor
                color: Kirigami.Theme.backgroundColor
                icono: escena.datos.sonando ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                nombre: "Reproducir o pausar"
                onClicked: escena.orden("PlayPause")
            }
            Icono { anchors.verticalCenter: parent.verticalCenter; tam: 20; icono: "media-skip-forward-symbolic"; nombre: "Siguiente"; onClicked: escena.orden("Next") }
            Icono {
                anchors.verticalCenter: parent.verticalCenter
                tam: 16
                icono: escena.datos.encima ? "window-unpin-symbolic" : "window-pin-symbolic"
                nombre: escena.datos.encima ? "Dejar solo en el escritorio" : "Mantener por encima de las ventanas"
                onClicked: escena.fijar()
            }
        }
    }

    Letra {
        id: letra
        x: tarjeta.x + 88
        y: escena.datos.letraArriba ? 18 - 8 - height : 196 + 8
        width: tarjeta.width - 88
        height: Math.max(1, escena.altoLetra * escena.cajon)
        visible: escena.cajon > 0
        opacity: tarjeta.opacity * Math.min(1, escena.cajon * 2)
        lineas: escena.datos.letra
        ms: escena.datos.ms
        sonando: escena.datos.sonando
        buscando: escena.datos.buscandoLetra
        onSalta: ms => escena.irA(Math.min(1, ms * 1000 / escena.datos.duracion))
    }
    // La pestaña del cajón, montada en el borde
    MouseArea {
        id: pestana
        x: letra.x + (letra.width - width) / 2
        y: (letra.visible && !escena.datos.letraArriba ? letra.y + letra.height : 196) - height / 2
        width: 92
        height: 22
        opacity: tarjeta.opacity
        visible: opacity > 0
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Accessible.role: Accessible.Button
        Accessible.name: escena.datos.letraAbierta ? "Esconder la letra" : "Ver la letra"
        onClicked: escena.alternarLetra()
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.highlightColor, pestana.containsMouse ? 0.55 : 0.3))
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.7)
            Row {
                anchors.centerIn: parent
                spacing: 5
                Text { anchors.verticalCenter: parent.verticalCenter; text: "Letra"; color: Kirigami.Theme.textColor; font.pixelSize: 12 }
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12
                    height: 12
                    roundToIconSize: false
                    source: "go-down-symbolic"
                    isMask: true
                    color: Kirigami.Theme.textColor
                    rotation: (escena.datos.letraArriba ? 180 : 0) + 180 * escena.cajon
                }
            }
        }
    }

    Image { source: "sombra.webp"; x: -20; y: 190; width: 200; height: 60; opacity: 1 - Math.min(0.7, Math.abs(escena.datos.balanceo) / 20) }
    Item {
        width: escena.anchoTorreta
        height: escena.altoTorreta
        clip: true
        transform: Rotation { origin.x: escena.anchoTorreta / 2; origin.y: escena.altoTorreta - 12; angle: escena.datos.balanceo }
        Image {
            source: "torreta.webp"
            width: parent.width * 10
            height: parent.height * 9
            x: -(escena.datos.cuadro % 10) * parent.width
            y: -Math.floor(escena.datos.cuadro / 10) * parent.height
            smooth: true
        }
    }

    // El láser va del ojo al cubo reflector, que lo devuelve convertido en la barra
    Item {
        id: laser
        readonly property bool encendido: escena.hay && escena.datos.cuadro >= 14
        readonly property real dx: cubo.x + cubo.width * 0.3 - escena.ojo.x
        readonly property real dy: cubo.lenteY - escena.ojo.y
        x: escena.ojo.x
        y: escena.ojo.y
        width: Math.hypot(dx, dy)
        height: 0
        transformOrigin: Item.TopLeft
        rotation: Math.atan2(dy, dx) * 180 / Math.PI
        opacity: encendido ? tarjeta.opacity : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Rectangle { y: -4; width: parent.width; height: 8; radius: 4; color: "#ff2a1a"; opacity: 0.22; antialiasing: true }
        Rectangle { y: -1.25; width: parent.width; height: 2.5; color: "#ff5a48"; antialiasing: true }
        Rectangle { x: -4; y: -4; width: 8; height: 8; radius: 4; color: "#ffb0a4"; opacity: 0.8 }
    }
    Item {
        id: cubo
        // Dónde cae en la imagen la lente de la derecha
        readonly property real lenteX: x + width * 0.75
        readonly property real lenteY: tarjeta.y + carril.y + carril.height / 2
        width: 48
        height: 48
        x: tarjeta.x + carril.x - 3 - width * 0.88
        y: lenteY - height * 0.51
        opacity: tarjeta.opacity
        Image { anchors.fill: parent; source: "cubo.webp"; mipmap: true }
        Image { anchors.fill: parent; source: "cubo-laser.webp"; mipmap: true; opacity: laser.encendido ? 1 : 0; Behavior on opacity { NumberAnimation { duration: 180 } } }
    }
    Rectangle {
        x: cubo.lenteX
        y: tarjeta.y + carril.y
        width: tarjeta.x + carril.x + carril.height - x
        height: carril.height
        radius: carril.radius
        color: "#ff4a3a"
        opacity: laser.opacity
    }
}

import QtQuick

// La carátula de la tarjeta. Al cambiar de canción, la vieja cae por el portal azul y la nueva sale del naranja
Item {
    id: marco
    property string foto
    property string cancion
    property real radius: 14
    property int actual: 0          // cuál de las dos se ve
    property string vista           // la canción que se está enseñando
    property string fotoVista
    readonly property var hojas: [una, otra]
    readonly property bool cayendo: caida.running

    onFotoChanged: espera.restart()
    onCancionChanged: espera.restart()
    Component.onCompleted: poner()
    function poner() { hojas[actual].foto = foto; vista = cancion; fotoVista = foto }
    Timer {
        id: espera
        interval: marco.foto === marco.fotoVista ? 800 : 200  // el título llega antes que la carátula
        onTriggered: {
            if (caida.running || carga.running) { restart(); return }
            if (marco.cancion === marco.vista && marco.foto === marco.fotoVista) return
            if (!marco.cancion || !marco.vista || marco.cancion === marco.vista || !marco.visible) { marco.poner(); return }
            marco.hojas[1 - marco.actual].foto = marco.foto
            marco.vista = marco.cancion
            marco.fotoVista = marco.foto
            carga.vueltas = 0
            carga.start()
        }
    }
    Timer {  // cae cuando la nueva ya se ha descargado, o a los dos segundos
        id: carga
        property int vueltas
        interval: 80
        repeat: true
        onTriggered: if (marco.hojas[1 - marco.actual].cargada || ++vueltas > 25) { stop(); caida.start() }
    }
    property real bajaVieja: 0
    property real bajaNueva: -1
    SequentialAnimation {
        id: caida
        NumberAnimation { targets: [azul, naranja]; property: "abierto"; from: 0; to: 1; duration: 200; easing.type: Easing.OutBack }
        ParallelAnimation {
            NumberAnimation { target: marco; property: "bajaVieja"; from: 0; to: 1.05; duration: 420; easing.type: Easing.InQuad }
            SequentialAnimation {
                PauseAnimation { duration: 260 }
                NumberAnimation { target: marco; property: "bajaNueva"; from: -1.05; to: 0; duration: 520; easing.type: Easing.OutBounce }
            }
        }
        NumberAnimation { targets: [azul, naranja]; property: "abierto"; to: 0; duration: 180; easing.type: Easing.InQuad }
        onFinished: { marco.actual = 1 - marco.actual; marco.bajaVieja = 0; marco.bajaNueva = -1 }
    }
    Item {
        anchors.fill: parent
        clip: true
        Caratula { id: una; width: parent.width; height: parent.height; radius: marco.radius; y: height * (marco.actual === 0 ? marco.bajaVieja : marco.bajaNueva); visible: marco.actual === 0 || caida.running }
        Caratula { id: otra; width: parent.width; height: parent.height; radius: marco.radius; y: height * (marco.actual === 1 ? marco.bajaVieja : marco.bajaNueva); visible: marco.actual === 1 || caida.running }
    }
    Portal { id: azul; tono: "#27a7ff"; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - height / 2 - 4 }
    Portal { id: naranja; tono: "#ff9a1f"; anchors.horizontalCenter: parent.horizontalCenter; y: -height / 2 + 4 }
}

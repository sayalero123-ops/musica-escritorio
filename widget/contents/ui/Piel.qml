import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

// Fondo y borde de las piezas: los de la skin del escritorio (widget local.skins) si la hay; si no, los del tema de KDE
QtObject {
    id: piel
    property var skin: null
    readonly property color fondo: skin?.fondo ? Qt.alpha(skin.fondo, skin.alfa) : Qt.alpha(Kirigami.Theme.backgroundColor, 0.95)
    readonly property color linea: Qt.alpha(skin?.texto ?? Kirigami.Theme.textColor, 0.1)
    readonly property int radio: 18

    // skin-colores apunta la skin y después cambia los colores de KDE: esa es la señal para volver a leerla
    readonly property color aviso: Kirigami.Theme.backgroundColor
    onAvisoChanged: espera.restart()
    property Timer espera: Timer { id: espera; interval: 300; running: true; onTriggered: lector.connectSource('cat "$HOME/.config/skin-colores"; echo "$HOME"') }
    property var lista: null
    property P5Support.DataSource lector: P5Support.DataSource {
        id: lector
        engine: "executable"
        onNewData: (orden, datos) => {
            disconnectSource(orden)
            const [id, casa] = String(datos["stdout"]).trim().split("\n")
            if (!casa) { piel.skin = null; return }
            if (!piel.lista) {
                const c = Qt.createComponent("file://" + casa + "/.local/share/plasma/plasmoids/local.skins/contents/ui/Skins.qml")
                if (c.status === Component.Ready) piel.lista = c.createObject(piel)
            }
            piel.skin = piel.lista ? piel.lista.buscar(id) : null
        }
    }
}

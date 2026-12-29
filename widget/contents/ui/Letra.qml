import QtQuick
import org.kde.kirigami as Kirigami

// La letra, con los colores de la skin: la línea que suena, en el centro, se va rellenando. Un clic en otra salta a ella
Rectangle {
    id: panel
    property var lineas: []          // [[milisegundo, texto], …]
    property real ms: 0
    property bool sonando: false
    property bool buscando: false
    signal salta(real ms)

    readonly property int va: {
        let i = -1
        while (i + 1 < lineas.length && lineas[i + 1][0] <= ms) i++
        return i
    }
    onVaChanged: seguir()
    onLineasChanged: { soltado.stop(); lista.contentY = -lista.topMargin; Qt.callLater(seguir) }
    function seguir() {
        if (soltado.running || lista.moving || va < 0) return
        const l = lista.itemAtIndex(va)
        if (!l) { lista.positionViewAtIndex(va, ListView.Center); return }
        desliza.to = l.y + l.height / 2 - lista.height / 2
        desliza.restart()
    }

    radius: 20
    color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.94)
    border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.55)
    clip: true

    ListView {
        id: lista
        anchors { fill: parent; leftMargin: 22; rightMargin: 22; topMargin: 8; bottomMargin: 14 }
        model: panel.lineas
        clip: true
        topMargin: height / 2 - 18
        bottomMargin: height / 2 - 18
        cacheBuffer: 2000
        onMovementStarted: desliza.stop()
        onMovementEnded: soltado.restart()
        NumberAnimation { id: desliza; target: lista; property: "contentY"; duration: 380; easing.type: Easing.OutCubic }
        Timer { id: soltado; interval: 3500; onTriggered: panel.seguir() }  // la han movido con la rueda: vuelve sola

        delegate: Text {
            id: linea
            required property var modelData
            required property int index
            readonly property bool viva: index === panel.va
            readonly property string todo: modelData[1] || "♪"
            // Se rellena a la velocidad de la frase, y siempre acaba antes de la siguiente
            readonly property real dura: Math.min(todo.length * 75, 0.85 * ((panel.lineas[index + 1]?.[0] ?? modelData[0] + 5000) - modelData[0]))
            readonly property int letras: viva ? Math.max(0, Math.min(todo.length, Math.ceil((panel.ms - modelData[0]) / dura * todo.length))) : 0
            function limpio(t) { return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }

            width: ListView.view.width
            topPadding: 6
            bottomPadding: 6
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            text: !viva || letras >= todo.length ? limpio(todo)
                : limpio(todo.slice(0, letras)) + `<font color="${Qt.tint(Kirigami.Theme.backgroundColor, Qt.alpha(Kirigami.Theme.textColor, 0.5))}">` + limpio(todo.slice(letras)) + "</font>"
            color: viva ? Qt.tint(Kirigami.Theme.highlightColor, Qt.alpha(Kirigami.Theme.textColor, 0.6)) : Kirigami.Theme.textColor
            font.pixelSize: 17
            font.bold: viva
            scale: viva ? 1 : 0.88
            opacity: viva ? 1 : encima.containsMouse ? 0.9 : Math.max(0.2, 0.62 - 0.14 * Math.abs(index - panel.va))
            Behavior on scale { NumberAnimation { duration: 220 } }
            Behavior on opacity { NumberAnimation { duration: 220 } }
            MouseArea {
                id: encima
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { soltado.stop(); panel.salta(linea.modelData[0]) }
            }
        }
    }
    Text {
        anchors.centerIn: parent
        visible: panel.lineas.length === 0
        text: panel.buscando ? "Buscando la letra…" : "No he encontrado la letra de esta canción"
        color: Qt.alpha(Kirigami.Theme.textColor, 0.65)
        font.pixelSize: 14
    }
}

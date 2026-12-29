import QtQuick
import org.kde.taskmanager as Tareas
import org.kde.plasma.workspace.dbus as DBus

// Qué partes del escritorio se ven. Lo que está tapado por ventanas, o con la pantalla bloqueada, no se anima
QtObject {
    id: tapado
    property rect pantalla
    property var zonas: []                 // [x, y, ancho, alto] de cada ventana a la vista
    property bool completa: false          // hay una a pantalla completa
    property bool bloqueada: false
    property var fichas: []

    // Tapada del todo: se miran 7×7 puntos de la zona, porque pueden taparla varias ventanas a medias
    function cubre(x, y, ancho, alto) {
        if (bloqueada) return true
        if (!zonas.length) return false
        for (let i = 0; i < 7; i++) for (let j = 0; j < 7; j++) {
            const px = x + ancho * i / 6, py = y + alto * j / 6
            if (!zonas.some(z => px >= z[0] && px <= z[0] + z[2] && py >= z[1] && py <= z[1] + z[3])) return false
        }
        return true
    }
    property DBus.SignalWatcher cerrojo: DBus.SignalWatcher {
        busType: DBus.BusType.Session
        service: "org.freedesktop.ScreenSaver"
        path: "/ScreenSaver"
        iface: "org.freedesktop.ScreenSaver"
        function dbusActiveChanged(si) { tapado.bloqueada = si === true || String(si) === "true" }
    }
    property Tareas.VirtualDesktopInfo escritorios: Tareas.VirtualDesktopInfo {}
    property Tareas.ActivityInfo actividades: Tareas.ActivityInfo {}
    property Tareas.TasksModel ventanas: Tareas.TasksModel {
        groupMode: Tareas.TasksModel.GroupDisabled
        filterByVirtualDesktop: true
        virtualDesktop: tapado.escritorios.currentDesktop
        filterByActivity: true
        activity: tapado.actividades.currentActivity
        filterByScreen: true
        screenGeometry: tapado.pantalla
    }
    property Instantiator mira: Instantiator {
        model: tapado.ventanas
        delegate: QtObject {
            required property var model
            readonly property bool vale: model.IsWindow === true && !model.IsMinimized && !model.IsHidden
            readonly property bool toda: vale && model.IsFullScreen === true
            readonly property rect donde: model.Geometry ?? Qt.rect(0, 0, 0, 0)
            onValeChanged: tapado.reposo.restart()
            onTodaChanged: tapado.reposo.restart()
            onDondeChanged: tapado.reposo.restart()
        }
        onObjectAdded: (i, o) => { tapado.fichas.push(o); tapado.reposo.restart() }
        onObjectRemoved: (i, o) => { tapado.fichas = tapado.fichas.filter(f => f !== o); tapado.reposo.restart() }
    }
    property Timer reposo: Timer {
        interval: 400
        onTriggered: {
            const v = tapado.fichas.filter(f => f && f.vale)
            tapado.zonas = v.map(f => [f.donde.x - tapado.pantalla.x, f.donde.y - tapado.pantalla.y, f.donde.width, f.donde.height])
            tapado.completa = v.some(f => f.toda)
        }
    }
}

pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

Singleton {
    id: root

    property bool showBar: true
    property bool showLauncher: false
    property bool showAltTabSwitcher: false
    property bool showWallpaperSelector: false
    property bool showScreenCapture: false
    property bool isNotificationActionsMenuOpenVisible: false
    property bool showNotificationHistory: false
    property bool isLocking: false
    property string expandedBarModule: ""
    // Módulo da barra sob o mouse, pro tooltip. Guarda o nome e não o texto
    // porque quem sabe onde o módulo está na tela é o Bar.qml, que já resolve
    // nome -> módulo pro popup.
    property string hoveredBarModule: ""

    // Módulos da barra que têm gaveta, e por isso podem ser abertos de fora
    // (IPC e atalhos). Fonte única: antes esta lista estava copiada em três
    // lugares e um módulo novo só funcionava se os três fossem lembrados.
    // Fica de fora quem não tem painel (workspaces) e quem tem conteúdo só
    // pro menu do canto (powerProfile, colorPicker).
    readonly property var barModules: ["resources", "mprisPlayers", "dateTime", "weather", "stocks", "tray", "audio", "screen", "battery", "cornerMenu"]
    property string currentLauncherPage: ""
}

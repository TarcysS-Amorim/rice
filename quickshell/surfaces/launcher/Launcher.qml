pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.surfaces.launcher
import qs

Scope {
    id: scope

    function toggle() {
        if (!GlobalStates.showLauncher)
            LauncherService.resetToHome();
        GlobalStates.showLauncher = !GlobalStates.showLauncher;
    }

    function execute(id) {
        LauncherService.executeCommandById(id);
    }

    function launch(mode) {
        LauncherService.pushByName(mode, true);
        if (!GlobalStates.showLauncher)
            GlobalStates.showLauncher = true;
    }

    // ADAPTADO: o upstream ligava o LazyLoader direto em showLauncher, e isso
    // destrói a janela no instante em que o launcher fecha — antes de qualquer
    // animação de saída rodar.
    //
    // Tentar segurar com `active: showLauncher || closeHold.running` não
    // funciona: quando o handler de showLauncher roda, o binding do `active` já
    // reavaliou para false e a janela já morreu. Por isso o loader é comandado
    // por uma propriedade própria, que SÓ o timer desliga. Reabrir durante a
    // saída cancela o timer e reaproveita a mesma janela, que então refaz a
    // animação de entrada.
    property bool loaderActive: false

    Timer {
        id: closeHold
        // Tem que cobrir o closeDuration do LauncherWindow. Curto de propósito:
        // esta layer toma o foco de teclado como exclusivo, e segurá-la além da
        // animação atrasaria a volta do foco para o aplicativo.
        interval: Theme.animations.duration.faster + 20
        repeat: false
        onTriggered: scope.loaderActive = false
    }

    Connections {
        target: GlobalStates
        function onShowLauncherChanged() {
            if (GlobalStates.showLauncher) {
                closeHold.stop();
                scope.loaderActive = true;
            } else if (scope.loaderActive) {
                closeHold.restart();
            }
        }
    }

    LazyLoader {
        id: windowLoader
        active: scope.loaderActive && !GlobalCache.loadLockScreen
        component: LauncherWindow {}
    }
}
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs

/**
 * Modo gamer: o app em tela cheia fica com a máquina.
 *
 * Ligado, todas as superfícies do shell são DESCARREGADAS (`LazyLoader`
 * active: false, não visible: false) e os pollers dos serviços param. Sobra o
 * GamerButton.
 *
 * Por que também existe um arquivo, e não só o estado em memória: singleton
 * QML não pode ser destruído, então um serviço que já nasceu continua na RAM
 * mesmo parado. O jeito de ele custar zero é não nascer — e pra isso o
 * `gamer-mode on` reinicia o shell. O arquivo é o que o shell novo lê pra
 * saber que subiu em modo gamer, antes de montar qualquer superfície
 * (`blockLoading`, senão a barra pisca).
 *
 * O arquivo é a fonte da verdade; o IPC escreve nele e segue o que ele diz.
 */
Singleton {
    id: root

    property bool active: false

    readonly property string fileState: {
        try {
            return stateFile.text().trim();
        } catch (e) {
            return "";
        }
    }

    onFileStateChanged: root.active = root.fileState === "on"
    Component.onCompleted: root.active = root.fileState === "on"

    function set(on: bool): void {
        root.active = on;
        // Grava com execDetached, e não pelo FileView: é uma linha, e assim o
        // arquivo e a memória não têm como divergir se o shell morrer no meio.
        Quickshell.execDetached(["sh", "-c", `printf '%s' ${on ? "on" : "off"} > '${Paths.gamerModeFile}'`]);
    }

    FileView {
        id: stateFile

        path: Paths.gamerModeFile
        watchChanges: true
        blockLoading: true
        printErrors: false
        onFileChanged: this.reload()
    }
}

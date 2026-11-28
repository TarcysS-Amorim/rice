pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs

// Alimenta o visualizer da ilha de mídia. O cava roda em modo raw/ascii e
// despeja uma linha por quadro no stdout; cada linha traz `bars` números
// separados por ";" (bar_delimiter = 59), de 0 a asciiMaxRange.
//
// O processo só existe enquanto `active` for true, ou seja, enquanto houver
// mídia tocando — pausou, o cava morre, pra não comer CPU à toa.
Singleton {
    id: root

    // O config do cava é gerado pelo Nix (nix/rice-sistema.nix) e fica no
    // /nix/store; o caminho e o número de barras chegam por variável de
    // ambiente, igual ao BN_SCRIPTS. Os valores de reserva abaixo são os
    // mesmos do Nix, pra o shell ainda funcionar se for aberto num terminal
    // sem as variáveis da sessão.
    readonly property string configPath: Quickshell.env("BN_CAVA_CONFIG") || ""
    readonly property int bars: Number(Quickshell.env("BN_CAVA_BARS")) || 14
    readonly property int asciiMaxRange: 1000

    // Tempo que a ilha segura o visualizer depois de pausar, pra não piscar na
    // troca de faixa (o player passa por Paused por um instante no meio).
    readonly property int graceMs: 1000

    readonly property bool mediaPlaying: MprisService.isAnyPlaying

    // "Tocando" do ponto de vista da ilha: liga na hora, desliga só depois da
    // carência. É isto que liga o processo e o visualizer — a bar é uma por
    // monitor, então quem manda no estado é o serviço, não cada instância.
    property bool active: false

    onMediaPlayingChanged: {
        if (mediaPlaying) {
            graceTimer.stop();
            active = true;
        } else {
            graceTimer.restart();
        }
    }

    Component.onCompleted: active = mediaPlaying

    Timer {
        id: graceTimer
        interval: root.graceMs
        onTriggered: root.active = false
    }

    // Último quadro, com `bars` valores normalizados em 0..1.
    property var values: root._zeros()

    function _zeros() {
        return new Array(root.bars).fill(0);
    }

    onActiveChanged: {
        retryTimer.stop();
        if (active) {
            if (configPath === "") {
                console.warn("CavaService: sem BN_CAVA_CONFIG, visualizer desligado");
                return;
            }
            cavaProc.running = true;
        } else {
            cavaProc.running = false;
            values = _zeros();
        }
    }

    Process {
        id: cavaProc
        command: ["cava", "-p", root.configPath]

        stdout: SplitParser {
            // O separador de quadro no modo ascii é o \n, que já é o padrão do
            // SplitParser. O que vem dentro da linha é que usa o ";".
            onRead: data => {
                const campos = data.split(";");
                const quadro = [];
                for (const campo of campos) {
                    if (campo === "")
                        continue;  // o cava fecha a linha com um ";" sobrando
                    const n = Number(campo);
                    quadro.push(isNaN(n) ? 0 : Math.min(1, Math.max(0, n / root.asciiMaxRange)));
                }
                if (quadro.length > 0)
                    root.values = quadro;
            }
        }

        onExited: {
            root.values = root._zeros();
            // Saiu sozinho enquanto ainda devia estar tocando (cava caiu, ou o
            // PipeWire piscou): tenta de novo, mas com intervalo, pra não virar
            // laço quente se o binário não existir.
            if (root.active)
                retryTimer.restart();
        }
    }

    Timer {
        id: retryTimer
        interval: 2000
        onTriggered: if (root.active && !cavaProc.running)
            cavaProc.running = true
    }
}

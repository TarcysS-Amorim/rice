pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.services
import qs.components
import qs.surfaces.bar.modules.controlcenter

/**
 * Áudio num ícone só — antes eram dois na faixa, saída e entrada.
 *
 * A gaveta é o `AudioPage`, que já lista dispositivos de saída, aplicações
 * tocando e dispositivos de entrada, com o clique definindo o padrão do
 * Pipewire e o atual marcado.
 */
BarModule {
    id: root

    name: "audio"
    showSegment: false
    baseWidth: Theme.sizes.barModuleBaseHeight
    expandedWidth: Theme.sizes.barAudioMenuWidth
    expandedHeight: Theme.sizes.barAudioMenuHeight

    menuIcon: AudioService.materialSymbolSink
    // O nome do dispositivo de saída atual, que é a pergunta que esse ícone
    // costuma responder.
    tooltip: AudioService.sink?.description ?? "Áudio"

    initialContent: Item {
        MaterialSymbol {
            anchors.centerIn: parent
            // Já troca sozinho com o volume e com o mudo.
            iconName: AudioService.materialSymbolSink
            iconSize: 20
            color: AudioService.sink?.audio?.muted ? Theme.colors.textMuted : Theme.colors.textBright
            weight: 500
        }
    }

    expandedContent: AudioPage {}
}

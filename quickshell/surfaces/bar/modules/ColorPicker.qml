pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.services
import qs.components
import qs.surfaces.bar.modules.controlcenter

/**
 * Conta-gotas. Sem gaveta própria: o clique chama o hyprpicker direto e o
 * `ColorPickerService` copia o hex. O `expandedContent` existe só pro menu do
 * canto, que mostra o histórico de cores.
 */
BarModule {
    id: root

    name: "colorPicker"
    showSegment: false
    enableClickToExpand: false
    baseWidth: Theme.sizes.barModuleBaseHeight

    menuIcon: ColorPickerService.materialSymbol
    tooltip: "Conta-gotas"

    /**
     * Fecha o que estiver aberto e só então chama o picker.
     *
     * A barra escurece o desktop em 14% enquanto há gaveta aberta, e a gaveta
     * em si leva `verySlow` pra recolher. O hyprpicker lê o pixel da tela como
     * ele está: disparado antes disso, devolve a cor escurecida pelo overlay.
     * O `pick()` já dorme antes de chamar o binário, então o atraso vai por
     * ali — derivado dos tokens, pra continuar certo se as durações mudarem.
     */
    function pick(): void {
        const wasOpen = GlobalStates.expandedBarModule !== "";
        GlobalStates.expandedBarModule = "";

        const settleMs = wasOpen ? Theme.animations.duration.verySlow + 50 : 100;
        ColorPickerService.pick("hex", settleMs / 1000);
    }

    initialContent: Item {
        MaterialSymbol {
            id: icon

            anchors.centerIn: parent
            iconName: ColorPickerService.materialSymbol
            iconSize: 20
            color: Theme.colors.textBright
            weight: 500
            scale: clickArea.containsPress ? 0.86 : (root.isHovered ? 1.12 : 1)

            Behavior on scale {
                NumberAnimation {
                    duration: Theme.animations.duration.normal
                    easing.type: Theme.animations.easing.outBack
                }
            }
        }

        MouseArea {
            id: clickArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.isHovered = true
            onExited: root.isHovered = false
            onClicked: root.pick()
        }
    }

    expandedContent: ColorPickerPage {}
}

pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.services
import qs.components
import qs.surfaces.bar.modules.controlcenter

/**
 * Brilho e modo noturno.
 *
 * A gaveta é o `ScreenPage`: um slider por monitor e o interruptor do
 * hyprsunset. O trabalho pesado já estava no `BrightnessService`, que fala DDC/
 * CI com o monitor externo (`ddcutil -b <bus> setvcp 10`) por `execDetached`,
 * nunca travando a UI, e com debounce de 500 ms que enfileira o último valor —
 * sem isso o ddcutil não acompanha o arrasto do slider.
 */
BarModule {
    id: root

    name: "screen"
    showSegment: false
    baseWidth: Theme.sizes.barModuleBaseHeight
    expandedWidth: Theme.sizes.barScreenMenuWidth
    expandedHeight: Theme.sizes.barScreenMenuHeight

    menuIcon: BrightnessService.materialSymbol
    tooltip: BrightnessService.hyprsunsetEnabled ? "Brilho · modo noturno ligado" : "Brilho e modo noturno"

    initialContent: Item {
        MaterialSymbol {
            anchors.centerIn: parent
            iconName: BrightnessService.materialSymbol
            iconSize: 20
            color: BrightnessService.hyprsunsetEnabled ? Theme.colors.warning : Theme.colors.textBright
            filled: BrightnessService.hyprsunsetEnabled
            weight: 500

            Behavior on color {
                ColorAnimation {
                    duration: Theme.animations.duration.slower
                    easing.type: Theme.animations.easing.outExpo
                }
            }
        }
    }

    expandedContent: ScreenPage {}
}

pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import qs
import qs.services
import qs.components

BarModule {
    id: root
    name: "powerProfile"

    // Botão simples: não abre painel, só cicla o perfil. O painel completo
    // (com os três perfis listados) vive no módulo de bateria, que não existe
    // neste desktop.
    baseWidth: Theme.sizes.barModuleBaseHeight
    enableClickToExpand: false

    // Na ordem em que o clique esquerdo anda: Desempenho -> Equilíbrio ->
    // Economia -> Desempenho. O direito faz o contrário e o do meio volta pro
    // Equilíbrio, como já era.
    readonly property var profiles: [PowerProfile.Performance, PowerProfile.Balanced, PowerProfile.PowerSaver]

    readonly property string profileName: {
        switch (PowerProfiles.profile) {
        case PowerProfile.PowerSaver:
            return "Economia";
        case PowerProfile.Performance:
            return "Desempenho";
        default:
            return "Equilíbrio";
        }
    }

    menuIcon: PowerProfilesService.materialSymbol
    tooltip: profileName

    readonly property color accent: {
        switch (PowerProfiles.profile) {
        case PowerProfile.PowerSaver:
            return Theme.colors.success;
        case PowerProfile.Performance:
            return Theme.colors.warning;
        default:
            return Theme.colors.textBright;
        }
    }

    function cycle(step) {
        const index = profiles.indexOf(PowerProfiles.profile);
        const next = profiles[((index === -1 ? 1 : index) + step + profiles.length) % profiles.length];
        PowerProfilesService.setPowerProfile(next);
    }

    initialContent: Item {
        anchors.fill: parent

        MaterialSymbol {
            id: icon

            anchors.centerIn: parent
            iconName: PowerProfilesService.materialSymbol
            iconSize: 20
            color: root.accent
            filled: PowerProfiles.profile !== PowerProfile.Balanced
            weight: 500
            scale: clickArea.containsPress ? 0.86 : (root.isHovered ? 1.12 : 1)

            Behavior on color {
                ColorAnimation {
                    duration: Theme.animations.duration.slower
                    easing.type: Theme.animations.easing.outExpo
                }
            }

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
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

            onEntered: root.isHovered = true
            onExited: root.isHovered = false

            onClicked: mouse => {
                switch (mouse.button) {
                case Qt.RightButton:
                    root.cycle(-1);
                    break;
                case Qt.MiddleButton:
                    PowerProfilesService.setPowerProfile(PowerProfile.Balanced);
                    break;
                default:
                    root.cycle(1);
                    break;
                }
                mouse.accepted = true;
            }

            onWheel: wheel => root.cycle(wheel.angleDelta.y > 0 ? 1 : -1)
        }
    }
}

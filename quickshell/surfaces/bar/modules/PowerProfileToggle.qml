pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import qs
import qs.services
import qs.components
import "../../../lib/ColorUtils.js" as ColorUtils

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

    readonly property string profileName: root.nameFor(PowerProfiles.profile)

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

    function nameFor(profile) {
        switch (profile) {
        case PowerProfile.PowerSaver:
            return "Economia";
        case PowerProfile.Performance:
            return "Desempenho";
        default:
            return "Equilíbrio";
        }
    }

    function descriptionFor(profile) {
        switch (profile) {
        case PowerProfile.PowerSaver:
            return "Menos frequência e menos consumo";
        case PowerProfile.Performance:
            return "Frequência máxima, o jogo manda";
        default:
            return "O padrão do sistema";
        }
    }

    function iconFor(profile) {
        switch (profile) {
        case PowerProfile.PowerSaver:
            return "eco";
        case PowerProfile.Performance:
            return "electric_bolt";
        default:
            return "balance";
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

    // Sem gaveta própria (o clique na faixa cicla), mas com conteúdo: é o que
    // o menu do canto monta na aba de desempenho. Lá a escolha é direta, que
    // é o que se quer de um painel — ciclar às cegas é gesto de ícone.
    expandedContent: Item {
        Column {
            anchors.fill: parent
            anchors.margins: Theme.sizes.barSegmentGap
            spacing: Theme.sizes.barSegmentGap

            Repeater {
                model: root.profiles

                delegate: StyledRectangle {
                    id: option

                    required property var modelData
                    property bool isHovered: false

                    readonly property bool isCurrent: PowerProfiles.profile === option.modelData

                    width: parent.width
                    height: 64
                    baseRadius: Theme.rounding.large

                    color: isCurrent ? ColorUtils.transparentize(Theme.colors.primary, 0.85) : (isHovered ? ColorUtils.transparentize(Theme.colors.textBright, Theme.opacities.barHover) : ColorUtils.transparentize(Theme.colors.white, 0.045))

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.animations.duration.standard
                            easing.type: Theme.animations.easing.outExpo
                        }
                    }

                    MaterialSymbol {
                        id: optionIcon

                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        iconName: root.iconFor(option.modelData)
                        iconSize: 24
                        color: option.isCurrent ? Theme.colors.textBright : Theme.colors.textPrimary
                        weight: 500
                    }

                    Column {
                        anchors.left: optionIcon.right
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        StyledText {
                            text: root.nameFor(option.modelData)
                            font.family: Theme.fontFamilies.main
                            font.pixelSize: Theme.fontPixelSizes.normal
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignLeft
                            width: parent.width
                        }

                        StyledText {
                            text: root.descriptionFor(option.modelData)
                            font.family: Theme.fontFamilies.main
                            font.pixelSize: Theme.fontPixelSizes.small
                            color: Theme.colors.textSecondary
                            horizontalAlignment: Text.AlignLeft
                            width: parent.width
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: option.isHovered = true
                        onExited: option.isHovered = false
                        onClicked: PowerProfilesService.setPowerProfile(option.modelData)
                    }
                }
            }
        }
    }
}

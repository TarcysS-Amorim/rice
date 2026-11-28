pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.services
import qs.components
import qs.surfaces.bar.modules.controlcenter
import "../../lib/ColorUtils.js" as ColorUtils

/**
 * O conteúdo da gaveta do canto: tudo junto, numa fileira de abas e uma área
 * de página.
 *
 * Duas origens, nenhuma cópia:
 *
 *  - os módulos do grupo da direita entram pelo `modules` e cada um traz o
 *    `expandedContent` da própria gaveta;
 *  - o que saiu da faixa (rede, bluetooth, notificações, atualizações) entra
 *    como página do `controlcenter/`, que são as mesmas de antes.
 *
 * A gravação não tem página: é uma aba que só existe gravando e cujo clique
 * encerra a gravação.
 */
Item {
    id: root

    /** Os BarModule do grupo da direita, na ordem em que aparecem na faixa. */
    property var modules: []

    readonly property real pad: Theme.sizes.barSegmentGap
    readonly property real chipSize: 34

    readonly property var entries: {
        const list = [];

        for (const m of root.modules) {
            if (!m || m.menuIcon === "")
                continue;
            list.push({
                icon: m.menuIcon,
                label: m.tooltip,
                page: m.expandedContent,
                action: null
            });
        }

        list.push({
            icon: NetworkService.materialSymbol,
            label: "Rede",
            page: networkComponent,
            action: null
        });
        list.push({
            icon: BluetoothService.materialSymbol,
            label: "Bluetooth",
            page: bluetoothComponent,
            action: null
        });
        list.push({
            icon: NotificationService.materialSymbol,
            label: "Notificações",
            page: notificationsComponent,
            action: null
        });
        list.push({
            icon: UpdateService.materialSymbol,
            label: "Atualizações",
            page: updatesComponent,
            action: null
        });

        if (GlobalData.isRecording)
            list.push({
                icon: "stop_circle",
                label: "Parar gravação",
                page: null,
                action: () => Quickshell.execDetached(["sh", "-c", `${Paths.screenRecordScript} stop quickshell notif`])
            });

        return list;
    }

    property int currentIndex: 0

    // Aba que some (a gravação acaba) não pode deixar a página pendurada num
    // índice que não existe mais.
    onEntriesChanged: if (currentIndex >= entries.length)
        currentIndex = 0;

    readonly property var currentEntry: entries[currentIndex] ?? null

    Component {
        id: networkComponent
        NetworkPage {}
    }
    Component {
        id: bluetoothComponent
        BluetoothPage {}
    }
    Component {
        id: notificationsComponent
        NotificationsPage {}
    }
    Component {
        id: updatesComponent
        UpdatesPage {}
    }

    // ------------------------------------------------------------- abas
    Flow {
        id: chips

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: root.pad * 2
        spacing: root.pad

        Repeater {
            model: root.entries

            delegate: StyledRectangle {
                id: chip

                required property var modelData
                required property int index
                property bool isHovered: false

                readonly property bool isCurrent: root.currentIndex === chip.index && chip.modelData.page !== null

                width: root.chipSize
                height: root.chipSize
                baseRadius: height / 2

                color: isCurrent ? ColorUtils.transparentize(Theme.colors.primary, 0.85) : (isHovered ? ColorUtils.transparentize(Theme.colors.textBright, Theme.opacities.barHover) : "transparent")

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animations.duration.standard
                        easing.type: Theme.animations.easing.outExpo
                    }
                }

                MaterialSymbol {
                    anchors.centerIn: parent
                    iconName: chip.modelData.icon
                    iconSize: 20
                    color: chip.isCurrent ? Theme.colors.textBright : Theme.colors.textPrimary
                    weight: 500
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: chip.isHovered = true
                    onExited: chip.isHovered = false
                    onClicked: {
                        if (chip.modelData.action)
                            chip.modelData.action();
                        else
                            root.currentIndex = chip.index;
                    }
                }
            }
        }
    }

    StyledText {
        id: title

        anchors.top: chips.bottom
        anchors.left: parent.left
        anchors.leftMargin: root.pad * 2
        anchors.topMargin: root.pad

        text: root.currentEntry?.label ?? ""
        font.family: Theme.fontFamilies.main
        font.pixelSize: Theme.fontPixelSizes.large
        font.weight: Font.DemiBold
    }

    // ----------------------------------------------------------- página
    Item {
        anchors.top: title.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.pad
        anchors.topMargin: root.pad

        Loader {
            anchors.fill: parent
            sourceComponent: root.currentEntry?.page ?? null
        }
    }
}

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Services.Mpris
import qs
import qs.services
import qs.components
import "../../../lib/ColorUtils.js" as ColorUtils
import "../../../lib/StringUtils.js" as StringUtils
import "../../../lib/AppUtils.js" as AppUtils

BarModule {
    id: root
    name: "mprisPlayers"

    // Com mídia tocando a ilha troca o ícone pelo visualizer do cava. Quem
    // segura o estado (e a carência de ~1s ao pausar) é o CavaService, porque
    // existe uma bar por monitor e todas têm que concordar.
    readonly property bool showVisualizer: CavaService.active

    // Geometria do visualizer. A largura da ilha sai daqui, então a espessura
    // e o vão das barras ficam definidos num lugar só e descem pro componente.
    readonly property real barThickness: 3
    readonly property real barGap: 3
    readonly property real visualizerMarginH: 10
    readonly property real visualizerMarginV: 8
    readonly property real visualizerWidth: (CavaService.bars * barThickness) + (Math.max(CavaService.bars - 1, 0) * barGap)

    readonly property real iconWidth: Theme.sizes.barModuleBaseHeight + 28

    baseWidth: showVisualizer ? Math.round(visualizerWidth + (visualizerMarginH * 2)) : iconWidth
    expandedWidth: 520
    expandedHeight: MprisService.players.length > 1 ? 274 : 220

    // O clique da ilha é todo tratado pelo MouseArea do initialContent (o
    // esquerdo muda de sentido conforme o estado), então o clique padrão do
    // BarModule fica desligado de vez.
    enableClickToExpand: false

    // O animWidth do BarModule nasce ligado ao baseWidth, mas a animação de
    // recolher quebra esse vínculo. Sem isto a ilha mudaria de largura só até a
    // primeira vez que o menu fosse aberto e fechado.
    onBaseWidthChanged: if (!isExpanded && !isAnimating)
        animWidth = baseWidth

    // As sequências de abrir/fechar ignoram o baseWidth enquanto correm, e o
    // `to:` delas é lido uma vez só, no início. Se a mídia trocar de estado no
    // meio da transição, a ilha pararia na largura antiga — e aí a área de
    // clique, que acompanha a ilha, não bateria mais com o que está desenhado.
    onIsAnimatingChanged: if (!isAnimating && !isExpanded && animWidth !== baseWidth)
        animWidth = baseWidth

    // O menu de mídia só faz sentido com algo tocando — parado, a ilha é só o
    // botão de retomar. O gate fica aqui, e não em cada entrada, porque além
    // do clique o módulo também é aberto pelo SUPER+SHIFT+P (GlobalShortcuts)
    // e pelo `bar toggleModule/openModule` (GlobalIpc), que são genéricos e
    // não devem saber de regra de módulo.
    //
    // Só barra a abertura: um menu já aberto continua aberto se a mídia parar,
    // senão pausar de dentro dele o fecharia na cara de quem clicou.
    Connections {
        target: GlobalStates
        function onExpandedBarModuleChanged() {
            if (GlobalStates.expandedBarModule === root.name && !root.showVisualizer)
                GlobalStates.expandedBarModule = "";
        }
    }

    initialContent: Item {
        MaterialSymbol {
            // Tocando é o visualizer que aparece, então aqui só sobram os dois
            // estados parados: sem mídia e pausado.
            iconName: MprisService.players.length > 0 ? "play_arrow" : "music_note"
            opacity: root.showVisualizer ? 0 : (MprisService.players.length === 0 ? 0.35 : 1)
            visible: opacity > 0
            anchors.centerIn: parent
            filled: false
            iconSize: MprisService.players.length === 0 ? 28 : 34

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.animations.duration.normal
                    easing.type: Theme.animations.easing.outCirc
                }
            }
        }

        CavaVisualizer {
            anchors.fill: parent
            anchors.leftMargin: root.visualizerMarginH
            anchors.rightMargin: root.visualizerMarginH
            anchors.topMargin: root.visualizerMarginV
            anchors.bottomMargin: root.visualizerMarginV
            barThickness: root.barThickness
            barGap: root.barGap
            opacity: root.showVisualizer ? 1 : 0
            visible: opacity > 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.animations.duration.normal
                    easing.type: Theme.animations.easing.outCirc
                }
            }
        }

        // Irmão do ícone e do visualizer, nunca filho: o ícone some ao tocar
        // (opacity 0 -> visible false) e levaria a área de clique junto, e as
        // barras do visualizer ficariam por cima. Preenche o Item inteiro, que
        // o Loader do BarModule já estica até as bordas da ilha, e o z garante
        // a cobertura nos dois estados mesmo se a ordem acima mudar.
        MouseArea {
            anchors.fill: parent
            z: 1
            hoverEnabled: true
            cursorShape: root.showVisualizer || MprisService.lastPlayer ? Qt.PointingHandCursor : Qt.ArrowCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onEntered: root.isHovered = true
            onExited: root.isHovered = false

            onClicked: mouse => {
                // Tocando, a ilha é o visualizer e os dois botões abrem o menu:
                // não há mais o ícone de play pra dar sentido ao toque direto.
                if (root.showVisualizer) {
                    GlobalStates.expandedBarModule = root.name;
                } else if (mouse.button === Qt.LeftButton) {
                    // Parado, o esquerdo só retoma a última mídia que tocou. Se
                    // o player sumiu, o lastPlayer já cai pro próximo; se não há
                    // nenhum, o clique não faz nada. O direito também não abre
                    // menu aqui (ver as Connections lá em cima).
                    const player = MprisService.lastPlayer;
                    if (player && player.canTogglePlaying) {
                        // Mesmo cuidado do menu: desarma o restaurar-ao-desmutar
                        // do MprisService, senão ele desfaz o toque seguinte.
                        MprisService.prevPlayingPlayers = [];
                        player.togglePlaying();
                    }
                }
                mouse.accepted = true;
            }
        }
    }

    expandedContent: Item {
        id: expandedContentItem
        Component.onCompleted: forceActiveFocus()

        property int focusedPlayerIndex: MprisService.bestPlayerIndex
        property var focusedPlayer: MprisService.players.length > 0 ? MprisService.players[focusedPlayerIndex] : null
        property var playerPlaceholder: [
            {
                "isPlaceholder": true,
                "identity": "Placeholder"
            }
        ]

        Keys.onPressed: event => {
            const count = MprisService.players.length;
            if (count === 0)
                return;

            if (event.key === Qt.Key_Tab) {
                expandedContentItem.focusedPlayerIndex = Math.min((expandedContentItem.focusedPlayerIndex + 1), count - 1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab) {
                expandedContentItem.focusedPlayerIndex = Math.max((expandedContentItem.focusedPlayerIndex - 1), 0);
                event.accepted = true;
            } else if (event.key === Qt.Key_Space) {
                if (expandedContentItem.focusedPlayer && expandedContentItem.focusedPlayer.canTogglePlaying) {
                    MprisService.prevPlayingPlayers = [];
                    expandedContentItem.focusedPlayer.togglePlaying();
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                if (expandedContentItem.focusedPlayer && expandedContentItem.focusedPlayer.canGoNext) {
                    MprisService.prevPlayingPlayers = [];
                    expandedContentItem.focusedPlayer.next();
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_H) {
                if (expandedContentItem.focusedPlayer && expandedContentItem.focusedPlayer.canGoPrevious) {
                    MprisService.prevPlayingPlayers = [];
                    expandedContentItem.focusedPlayer.previous();
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_S) {
                if (expandedContentItem.focusedPlayer && expandedContentItem.focusedPlayer.shuffleSupported) {
                    expandedContentItem.focusedPlayer.shuffle = !expandedContentItem.focusedPlayer.shuffle;
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_F) {
                if (expandedContentItem.focusedPlayer) {
                    Quickshell.execDetached(["hyprctl", "eval", `require("hyprland.lua.utils.windows"):focus("${expandedContentItem.focusedPlayer.desktopEntry}")`]);
                    GlobalStates.expandedBarModule = "";
                    if (expandedContentItem.focusedPlayer.canRaise) {
                        expandedContentItem.focusedPlayer.raise();
                    }
                }
                event.accepted = true;
            } else if (event.key === Qt.Key_R) {
                if (expandedContentItem.focusedPlayer) {
                    if (expandedContentItem.focusedPlayer.loopState === MprisLoopState.None) {
                        expandedContentItem.focusedPlayer.loopState = MprisLoopState.Playlist;
                    } else if (expandedContentItem.focusedPlayer.loopState === MprisLoopState.Playlist) {
                        expandedContentItem.focusedPlayer.loopState = MprisLoopState.Track;
                    } else {
                        expandedContentItem.focusedPlayer.loopState = MprisLoopState.None;
                    }
                }
                event.accepted = true;
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: mouse => mouse.accepted = false
        }

        ColumnLayout {
            id: mainColumn
            anchors.fill: parent
            anchors.margins: 8
            spacing: 8
            clip: true

            StyledSelector {
                id: playerSelector
                Layout.fillWidth: true
                Layout.preferredHeight: opacity * 44
                Layout.alignment: Qt.AlignTop
                entries: MprisService.players
                displayText: entry => entry ? entry.identity : ""
                currentIndex: expandedContentItem.focusedPlayerIndex
                onClicked: expandedContentItem.focusedPlayerIndex = currentIndex
                opacity: MprisService.players.length > 1 ? 1 : 0
                visible: playerSelector.opacity > 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: Theme.animations.duration.normal
                        easing.type: Theme.animations.easing.outCirc
                    }
                }

                Binding {
                    target: playerSelector
                    property: "currentIndex"
                    value: expandedContentItem.focusedPlayerIndex
                }
            }

            StyledClippingRectangle {
                id: swipeZone
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignBottom
                baseRadius: Theme.rounding.large
                color: "transparent"

                SwipeView {
                    id: swipeable
                    anchors.fill: parent
                    spacing: 16
                    currentIndex: expandedContentItem.focusedPlayerIndex
                    Component.onCompleted: contentItem.highlightMoveDuration = 300
                    onCurrentIndexChanged: expandedContentItem.focusedPlayerIndex = currentIndex
                    interactive: true
                    clip: true

                    Repeater {
                        model: ScriptModel {
                          values: MprisService.players.length > 0 ? MprisService.players : expandedContentItem.playerPlaceholder
                          objectProp: "identity"
                          // ADAPTADO: ScriptModel.comparisonMode/ObjectComparison não existe no
                          // Quickshell 0.3.0 (conferido em src/core/scriptmodel.hpp). Com o
                          // objectProp acima a comparação já é por chave, que é o equivalente.
                          // comparisonMode: ObjectComparison.Identity
                        }

                        StyledRectangle {
                            id: currentPlayer
                            required property int index
                            required property var modelData

                            property var player: modelData
                            property bool isVisible: swipeable.currentIndex === index
                            property var mprisJson: MprisService.json[playerDbusName]
                            property string playerDbusName: (player.dbusName ?? "").replace("org.mpris.MediaPlayer2.", "")
                            property string playerArtPath: (mprisJson?.localPath || player?.trackArtUrl) ?? ""
                            property bool isPlaceholder: player.isPlaceholder ?? false
                            property bool showVolumeIndicator: false
                            property bool haveMprisVolume: (player?.volumeSupported && player?.canControl && !isNaN(Number(player?.volume))) ?? false
                            property var stream: AudioService.streams.filter(s => {
                                var a = player.identity.toLowerCase(), b = s.name.toLowerCase();
                                return a.includes(b) || b.includes(a);
                            })[0] || null
                            property real currentVolume: haveMprisVolume ? player.volume : (stream ? stream.audio.volume : 0)

                            color: "transparent"
                            baseRadius: Theme.rounding.large

                            MouseArea {
                                visible: !currentPlayer.isPlaceholder
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Quickshell.execDetached(["hyprctl", "eval", `require("hyprland.lua.utils.windows"):focus("${expandedContentItem.focusedPlayer.desktopEntry}")`]);
                                    GlobalStates.expandedBarModule = "";
                                    if (currentPlayer.player.canRaise)
                                        currentPlayer.player.raise();
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                StyledClippingRectangle {
                                    Layout.preferredWidth: parent.height
                                    Layout.preferredHeight: parent.height
                                    Layout.alignment: Qt.AlignVCenter
                                    baseRadius: currentPlayer.radius - parent.anchors.margins + 2
                                    color: trackArtContainerImage.visible ? "transparent" : Theme.colors.color4
                                    border.width: trackArtContainerImage.visible ? 1 : 0
                                    border.color: ColorUtils.transparentize(Theme.colors.white, 0.125)
                                    shadow: true
                                    forceShadow: true

                                    Image {
                                        id: trackArtContainerImage
                                        anchors.fill: parent
                                        source: Qt.resolvedUrl(currentPlayer.playerArtPath)
                                        visible: status === Image.Ready
                                        cache: true
                                        asynchronous: false
                                        fillMode: Image.PreserveAspectCrop
                                    }

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        iconSize: 148
                                        iconName: "music_note"
                                        color: Theme.colors.onPrimary
                                        visible: !trackArtContainerImage.visible
                                    }

                                    StyledRectangle {
                                        anchors.fill: parent
                                        baseRadius: currentPlayer.radius - 12 + 2 + 1
                                        color: "transparent"
                                        border.width: GlobalSettings.enableBorders ? 1 : 0
                                        border.color: "#11FFFFFF"
                                        visible: trackArtContainerImage.visible
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    // Title + Artist
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        StyledText {
                                            visible: currentPlayer.isPlaceholder
                                            text: "No media playing"
                                            font.pixelSize: Theme.fontPixelSizes.huge
                                            font.family: Theme.fontFamilies.text
                                            font.weight: Font.DemiBold
                                            horizontalAlignment: Text.AlignHCenter
                                            Layout.fillWidth: true
                                            opacity: 0.3
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: titleText1.font.pixelSize
                                            visible: !currentPlayer.isPlaceholder
                                            clip: true

                                            Row {
                                                id: marqueeRow
                                                property bool needsMarquee: titleText1.contentWidth > parent.width
                                                property real marqueeOffset: 0
                                                x: needsMarquee ? -marqueeOffset : 0
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 40

                                                StyledText {
                                                    id: titleText1
                                                    text: currentPlayer.player.trackTitle || "Unknown Title"
                                                    font.pixelSize: Theme.fontPixelSizes.huge
                                                    font.family: Theme.fontFamilies.text
                                                    font.weight: Font.DemiBold
                                                    horizontalAlignment: Text.AlignLeft
                                                }

                                                StyledText {
                                                    text: titleText1.text
                                                    font: titleText1.font
                                                    horizontalAlignment: Text.AlignLeft
                                                    visible: marqueeRow.needsMarquee
                                                }

                                                SequentialAnimation {
                                                    running: currentPlayer.isVisible && marqueeRow.needsMarquee
                                                    loops: Animation.Infinite
                                                    onRunningChanged: if (!running)
                                                        marqueeRow.marqueeOffset = 0
                                                    PauseAnimation {
                                                        duration: Theme.animations.duration.veryLong
                                                    }
                                                    NumberAnimation {
                                                        target: marqueeRow
                                                        property: "marqueeOffset"
                                                        from: 0
                                                        to: titleText1.contentWidth + marqueeRow.spacing
                                                        duration: (titleText1.contentWidth + marqueeRow.spacing) * 30
                                                        easing.type: Theme.animations.easing.linear
                                                    }
                                                }
                                            }
                                        }

                                        StyledText {
                                            visible: !currentPlayer.isPlaceholder
                                            text: currentPlayer.player.trackArtist || "Unknown Artist"
                                            font.pixelSize: Theme.fontPixelSizes.normal
                                            font.weight: Font.Normal
                                            font.family: Theme.fontFamilies.text
                                            color: Theme.colors.textPrimary
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignLeft
                                            Layout.fillWidth: true
                                        }

                                        Item {
                                            Layout.fillHeight: !currentPlayer.isPlaceholder
                                        }
                                    }

                                    // Progress bar + times
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        visible: !currentPlayer.isPlaceholder
                                        spacing: 6

                                        LinearProgressBar {
                                            id: progressSlider
                                            value: currentPlayer.player.length > 0 && currentPlayer.player.position <= currentPlayer.player.length ? currentPlayer.player.position / currentPlayer.player.length : 0
                                            enableBorder: true
                                            enableAnimation: false
                                            fillColor: Theme.colors.white
                                            backgroundColor: ColorUtils.transparentize(Theme.colors.white, 0.125)
                                            enableClick: true
                                            onClicked: val => currentPlayer.player.position = val * currentPlayer.player.length
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 11

                                            Timer {
                                                interval: 1000
                                                running: currentPlayer.isVisible && (currentPlayer.player.playbackState ?? -1) === MprisPlaybackState.Playing
                                                repeat: true
                                                onTriggered: if (currentPlayer.player.canSeek && currentPlayer.player.positionSupported) {
                                                    progressSlider.value = currentPlayer.player.position / currentPlayer.player.length;
                                                    positionText.text = StringUtils.formatPlayerTime(currentPlayer.player.position);
                                                }
                                            }
                                        }

                                        RowLayout {
                                            id: positionRow
                                            Layout.fillWidth: true

                                            StyledText {
                                                id: positionText
                                                text: StringUtils.formatPlayerTime(currentPlayer.player.position)
                                                font.family: Theme.fontFamilies.runde
                                                font.pixelSize: Theme.fontPixelSizes.smaller
                                                font.weight: Font.Medium
                                                opacity: 0.40
                                            }
                                            Item {
                                                Layout.fillWidth: true
                                            }
                                            MaterialSymbol {
                                              visible: currentPlayer.player.length >= 460800 // 128 hours
                                              iconName: "all_inclusive"
                                              weight: 200
                                              opacity: 0.40
                                            }
                                            StyledText {
                                                text: StringUtils.formatPlayerTime(currentPlayer.player.length)
                                                visible: currentPlayer.player.length < 460800 // 128 hours
                                                font.family: Theme.fontFamilies.runde
                                                font.pixelSize: Theme.fontPixelSizes.smaller
                                                font.weight: Font.Medium
                                                opacity: 0.40
                                            }
                                        }
                                    }

                                    Item {
                                        Layout.preferredHeight: 0
                                    }

                                    // Control buttons + Skip buttons
                                    RowLayout {
                                        visible: !currentPlayer.isPlaceholder
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignHCenter
                                        spacing: 4

                                        PlayerButton {
                                            Layout.alignment: Qt.AlignVCenter
                                            enabled: currentPlayer.player.canGoPrevious ?? false
                                            iconName: "skip_previous"
                                            iconSize: 34
                                            implicitWidth: iconSize + 2
                                            implicitHeight: iconSize + 2
                                            active: true
                                            onClicked: {
                                                currentPlayer.player.previous();
                                                MprisService.prevPlayingPlayers = [];
                                            }
                                        }

                                        PlayerButton {
                                            enabled: (currentPlayer.player.canControl && currentPlayer.player.shuffleSupported) ?? false
                                            iconName: "shuffle"
                                            iconSize: 36
                                            implicitWidth: iconSize + 8
                                            implicitHeight: iconSize + 8
                                            active: currentPlayer.player.shuffle ?? false
                                            onClicked: {
                                                currentPlayer.player.shuffle = !currentPlayer.player.shuffle;
                                                MprisService.prevPlayingPlayers = [];
                                            }
                                        }

                                        PlayerButton {
                                            enabled: currentPlayer.player.canTogglePlaying ?? false
                                            iconName: (currentPlayer.player.isPlaying ?? false) ? "pause" : "play_arrow"
                                            iconSize: 52
                                            active: true
                                            onClicked: {
                                                currentPlayer.player.togglePlaying();
                                                MprisService.prevPlayingPlayers = [];
                                            }
                                        }

                                        PlayerButton {
                                            enabled: (currentPlayer.player?.canControl && currentPlayer.player?.loopSupported) ?? false
                                            iconName: currentPlayer.player.loopState === MprisLoopState.Track ? "repeat_one" : "repeat"
                                            iconSize: 36
                                            implicitWidth: iconSize + 8
                                            implicitHeight: iconSize + 8
                                            active: (currentPlayer.player.loopState ?? MprisLoopState.None) !== MprisLoopState.None
                                            onClicked: {
                                                currentPlayer.player.loopState = currentPlayer.player.loopState === MprisLoopState.None ? MprisLoopState.Playlist : currentPlayer.player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None;
                                                MprisService.prevPlayingPlayers = [];
                                            }
                                        }

                                        PlayerButton {
                                            Layout.alignment: Qt.AlignVCenter
                                            enabled: currentPlayer.player.canGoNext ?? false
                                            iconSize: 34
                                            implicitWidth: iconSize + 2
                                            implicitHeight: iconSize + 2
                                            iconName: "skip_next"
                                            active: true
                                            onClicked: {
                                                currentPlayer.player.next();
                                                MprisService.prevPlayingPlayers = [];
                                            }
                                        }
                                    }
                                }
                            }

                            StyledIcon {
                                visible: !currentPlayer.isPlaceholder
                                iconName: AppUtils.getAppIcon(currentPlayer.player.identity, [...new Set(DesktopEntries.applications.values)], currentPlayer.playerDbusName.split("."))
                                iconSize: 24
                                useIconTheme: true
                                placeHolder: "applications-system"
                                replacements: Object.assign({}, currentPlayer.player.identity === "Mozilla zen" && {
                                    "firefox": "zen-browser"
                                })
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                anchors.margins: 8
                            }
                        }
                    }
                }
            }
        }
    }

    component PlayerButton: StyledIconButton {
        property bool active: false
        implicitWidth: iconSize
        implicitHeight: iconSize
        showBackground: false
        inactiveOpacity: !enabled ? 0.15 : active ? 1 : 0.5
        backgroundColor: active ? Theme.colors.gray6 : Theme.colors.gray4
        color: active ? Theme.colors.white : Theme.colors.gray10
        backgroundTransparency: 0.40
    }
}

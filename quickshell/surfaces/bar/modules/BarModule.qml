import QtQuick
import qs
import qs.components
import "../../../lib/ColorUtils.js" as ColorUtils

/**
 * Um módulo da barra contínua.
 *
 * O módulo é só o SEGMENTO: altura fixa (`Theme.sizes.barModuleBaseHeight`),
 * centrado na faixa, com fundo arredondado sutil em `bgSurface`. Quem desenha
 * o `expandedContent` é o popup único do Bar.qml, ancorado na borda de baixo
 * da barra e centrado neste módulo.
 *
 * Antes o próprio retângulo crescia de pílula pra painel. Numa faixa contínua
 * isso não dá: o segmento mora dentro de uma Row e crescer empurraria os
 * vizinhos — por isso a pílula e o painel viraram duas coisas.
 *
 * O módulo não sabe onde o popup aparece; ele só expõe `expandedContent`,
 * `expandedWidth` e `expandedHeight`. O popup do Bar.qml lê isso do módulo
 * ativo. Como Component captura o escopo onde foi declarado, o conteúdo
 * continua enxergando o `root` do módulo mesmo instanciado lá.
 */
Item {
    id: root

    property string name: "_barModule_"
    property int baseWidth: Theme.sizes.barModuleBaseHeight
    property int expandedWidth: 500
    property int expandedHeight: 500
    property bool isHovered: false
    property bool enableClickToExpand: true
    property bool enableAnimation: true
    // Os ícones de status (centro de controle) ficam soltos na faixa, sem
    // fundo de grupo — como na referência.
    property bool showSegment: true
    required property bool compactBar

    property Component initialContent: null
    property Component expandedContent: null

    // Texto que a barra mostra sob o módulo ao passar o mouse. Vazio, nenhum.
    property string tooltip: ""
    // Ícone que representa o módulo na fileira de abas do menu do canto.
    property string menuIcon: ""
    // Gaveta que encosta na borda da tela em vez de parar na margem. É do
    // menu do canto: ele pertence ao canto, e ali a gaveta continua a faixa
    // descendo pela lateral. Nos outros a margem é o que deixa claro de qual
    // ícone a gaveta saiu.
    property bool flushToEdge: false

    // Raio da moldura do popup. Fica aqui porque é o `expandedContent` de cada
    // módulo que precisa dele pra encaixar os cantos do conteúdo interno.
    readonly property real popupRadius: Theme.rounding.large

    readonly property bool isExpanded: GlobalStates.expandedBarModule === root.name && !GlobalCache.loadLockScreen

    signal rightButtonClicked

    // O aviso sai do `isHovered`, e não da MouseArea daqui, porque vários
    // módulos tratam o próprio hover lá dentro (o botão de mídia, o de
    // desempenho) e mesmo assim precisam de tooltip.
    onIsHoveredChanged: {
        if (root.tooltip === "")
            return;
        if (root.isHovered)
            GlobalStates.hoveredBarModule = root.name;
        else if (GlobalStates.hoveredBarModule === root.name)
            GlobalStates.hoveredBarModule = "";
    }

    implicitWidth: baseWidth
    implicitHeight: Theme.sizes.barModuleBaseHeight

    // Largura que muda sozinha (mídia trocando de ícone pro visualizer, ticker
    // entrando ou saindo) desliza em vez de pular.
    Behavior on baseWidth {
        enabled: root.enableAnimation
        NumberAnimation {
            duration: Theme.animations.duration.slower
            easing.type: Theme.animations.easing.outBack
        }
    }

    StyledClippingRectangle {
        id: segment

        anchors.fill: parent
        baseRadius: height / 2
        clip: true

        // Com o painel aberto o segmento some por inteiro — fundo junto com
        // conteúdo — pra não sobrar uma pílula vazia disputando atenção com a
        // gaveta. A largura fica: o módulo continua ocupando o lugar dele, e
        // os vizinhos não andam.
        //
        // Em tela cheia (compactBar) os segmentos também somem e sobra só a
        // faixa, que é o que o modo compacto sempre fez.
        readonly property bool hasBackground: root.showSegment && !root.compactBar && !root.isExpanded
        readonly property color segmentColor: GlobalSettings.transparentize && !GlobalSettings.isPowerSaverEnabled ? ColorUtils.transparentize(Theme.colors.bgSurface, Theme.opacities.barSegment) : Theme.colors.bgSurface

        color: hasBackground ? segmentColor : "transparent"

        Behavior on color {
            enabled: root.enableAnimation
            ColorAnimation {
                duration: Theme.animations.duration.standard
                easing.type: Theme.animations.easing.outExpo
            }
        }

        // O hover levanta o fundo um pouco. Fica numa camada própria pra somar
        // ao fundo do segmento em vez de substituí-lo.
        Rectangle {
            anchors.fill: parent
            radius: segment.radius
            color: ColorUtils.transparentize(Theme.colors.textBright, Theme.opacities.barHover)
            opacity: segment.hasBackground && root.isHovered ? 1 : 0

            Behavior on opacity {
                enabled: root.enableAnimation
                NumberAnimation {
                    duration: Theme.animations.duration.normal
                    easing.type: Theme.animations.easing.outExpo
                }
            }
        }

        // Com o painel aberto, a informação do segmento some: o conteúdo
        // desceu pra gaveta, e o que fica na faixa é só a boca de onde ela
        // saiu.
        //
        // É `opacity`, e não `visible`, de propósito: item invisível não
        // recebe mais clique, e vários módulos tratam o próprio clique aqui
        // dentro (os ícones do centro de controle, o botão de mídia). Com
        // opacidade zero eles somem da vista e continuam clicáveis, então
        // fechar pelo mesmo lugar que abriu continua funcionando.
        Loader {
            id: loader
            anchors.fill: parent
            active: true
            sourceComponent: root.initialContent

            opacity: root.isExpanded ? 0 : 1

            Behavior on opacity {
                enabled: root.enableAnimation
                NumberAnimation {
                    duration: Theme.animations.duration.normal
                    easing.type: Theme.animations.easing.outExpo
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.enableClickToExpand
            hoverEnabled: enabled
            cursorShape: root.enableClickToExpand ? Qt.PointingHandCursor : undefined
            onEntered: root.isHovered = true
            onExited: root.isHovered = false
            acceptedButtons: Qt.LeftButton | Qt.RightButton

            onClicked: mouse => {
                if (!root.enableClickToExpand) {
                    mouse.accepted = true;
                    return;
                }

                switch (mouse.button) {
                case Qt.LeftButton:
                    // Com o painel fora do segmento, clicar de novo no
                    // segmento fecha — não existe mais o caso "o clique caiu
                    // dentro do painel aberto".
                    GlobalStates.expandedBarModule = root.isExpanded ? "" : root.name;
                    break;
                case Qt.RightButton:
                    root.rightButtonClicked();
                    break;
                }
                mouse.accepted = true;
            }
        }
    }
}

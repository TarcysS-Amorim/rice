pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.components
import "../../lib/ColorUtils.js" as ColorUtils

/**
 * O painel de um módulo da barra: uma gaveta que sai da faixa, colada na borda
 * de baixo dela e centrada no módulo que a abriu.
 *
 * É um só pra barra inteira: ele lê `expandedContent`, `expandedWidth` e
 * `expandedHeight` do módulo ativo. Antes cada ilha virava o próprio painel
 * crescendo; numa faixa contínua o segmento não pode crescer sem empurrar os
 * vizinhos, então o painel saiu de dentro do módulo e veio pra cá.
 *
 * A abertura é só a altura desenrolando a partir da barra, com o conteúdo
 * parado em tamanho cheio por baixo do corte — o painel revela, não espreme.
 */
Item {
    id: root

    // Módulo ativo agora (null quando nada está aberto).
    property Item activeModule: null
    // Centro do módulo ativo em coordenadas desta Item, calculado pelo Bar.qml
    // — que é quem conhece a cadeia de grupos.
    property real anchorCenterX: 0
    property real edgeMargin: Theme.sizes.barPaddingH
    property bool enableAnimation: true
    // Cor da faixa, pras casquinhas que emendam a barra no painel.
    property color joinColor: Theme.colors.bgBase

    readonly property bool open: activeModule !== null

    // Segura o módulo (e a posição dele) enquanto a animação de fechar corre,
    // senão o conteúdo sumiria no primeiro frame e o painel escorregaria pro
    // canto da tela no meio do fade.
    property Item shown: null
    property real shownCenterX: 0

    // O zero é ignorado nos dois: entre fechar um módulo e abrir outro o
    // activeModule passa por null, e o anchorCenterX do Bar.qml vai a 0 junto.
    // Sem a guarda, o painel era posicionado nesse 0 por uma passada de
    // binding antes do valor bom chegar. Módulo nenhum tem centro 0 — o menor
    // possível é a margem da faixa mais meia largura.
    onActiveModuleChanged: if (activeModule) {
        shown = activeModule;
        if (anchorCenterX > 0)
            shownCenterX = anchorCenterX;
    }
    onAnchorCenterXChanged: if (open && anchorCenterX > 0)
        shownCenterX = anchorCenterX;

    anchors.fill: parent

    StyledClippingRectangle {
        id: panel

        readonly property real fullHeight: root.shown ? root.shown.expandedHeight : 0

        width: root.shown ? root.shown.expandedWidth : 0
        // A altura é a própria animação de abrir e fechar.
        height: root.open ? fullHeight : 0

        // Sem animação nenhuma no x: a gaveta nasce já no lugar e só desce.
        // Animar aqui fazia o painel atravessar a tela ao abrir — recolhido a
        // largura é 0, então o x parava no centro do módulo anterior (ou na
        // margem esquerda, logo depois de um reload) e a abertura arrastava
        // dali até a âncora nova.
        //
        // Seguir o módulo enquanto está aberto continua suave de graça: quem
        // move a âncora é a largura do próprio módulo, que já é animada, então
        // o x recebe a mudança em passos pequenos.
        x: Math.round(Math.max(root.edgeMargin, Math.min(root.shownCenterX - (width / 2), root.width - width - root.edgeMargin)))
        // Colado na faixa, sem respiro: a gaveta é um prolongamento da barra.
        y: Theme.sizes.barHeight

        baseRadius: root.shown ? root.shown.popupRadius : Theme.rounding.large

        // Mesma cor e mesma opacidade da faixa: a gaveta é feita do material
        // da barra, não de um cartão por cima dela. Com alfas diferentes a
        // emenda do canto aparecia como um arco sobre fundo claro.
        color: GlobalSettings.transparentize && !GlobalSettings.isPowerSaverEnabled ? ColorUtils.transparentize(Theme.colors.bgBase, Theme.opacities.barBackground) : Theme.colors.bgBase
        // Sem borda: a faixa também não tem, e o fio claro contornando o
        // painel era a última coisa riscando uma linha entre a barra e o
        // menu. Quem separa do desktop é a sombra.
        shadow: true
        clip: true

        visible: height > 0

        // O conteúdo só existe enquanto o painel existe: recolhido, o Loader
        // zera e os timers/gráficos de dentro morrem junto.
        onHeightChanged: if (height === 0 && !root.open) {
            root.shown = null;
        }

        Behavior on height {
            enabled: root.enableAnimation
            NumberAnimation {
                duration: Theme.animations.duration.slower
                easing.type: Theme.animations.easing.outExpo
            }
        }

        Keys.onEscapePressed: GlobalStates.expandedBarModule = ""

        // O conteúdo fica em tamanho cheio, preso no topo: quem revela é o
        // corte do painel. Se ele seguisse a altura animada, os layouts de
        // dentro recalculariam a cada frame e o painel abriria espremendo.
        Item {
            width: panel.width
            height: panel.fullHeight

            Loader {
                anchors.fill: parent
                active: root.shown !== null
                focus: true
                sourceComponent: root.shown ? root.shown.expandedContent : null
            }
        }
    }

    // A emenda. O canto arredondado de cima abre um vão em L entre a borda da
    // faixa e a curva do painel; sem nada ali aparece o desktop, e é esse
    // pedaço claro que corta a barra do menu ao meio. Preenchido com a cor da
    // faixa, o mesmo canto passa a ler como uma superfície só descendo pro
    // painel.
    //
    // É a peça dos cantos da tela de cabeça pra dentro: lá a casquinha sobra
    // pra fora da barra, aqui ela sobra pra dentro do vão.
    //
    // A altura acompanha a gaveta (e é cortada pelo clip) pra casquinha não
    // aparecer inteira enquanto o painel ainda tem 3 px de altura.
    component Join: Item {
        required property bool atRight

        // A casquinha é desenhada um pouco maior que o canto, de forma que o
        // arco dela caia PRA DENTRO do painel em vez de encostar no arco dele.
        // Duas bordas suavizadas encostando deixam uma fresta semitransparente
        // — e era por essa fresta que o desktop aparecia como um fio claro
        // contornando o canto. Invadindo, a sobra fica cor da faixa sobre cor
        // da faixa, invisível.
        readonly property real size: panel.radius + 4

        x: atRight ? panel.x + panel.width - width : panel.x
        y: panel.y
        width: size
        height: Math.min(size, panel.height)
        clip: true
        visible: panel.visible

        BarCorner {
            width: parent.size
            height: parent.size
            cornerRadius: parent.size
            fillColor: root.joinColor
            mirrored: parent.atRight
        }
    }

    Join {
        atRight: false
    }

    Join {
        atRight: true
    }
}

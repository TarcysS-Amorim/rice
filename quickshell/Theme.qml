pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs
import "./lib/ColorUtils.js" as ColorUtils

Singleton {
    id: root
    property var _colors: {
        try {
            return JSON.parse(colorjson.text());
        } catch (e) {
            return {};
        }
    }

    FileView {
        id: colorjson
        path: Paths.colorsJsonFile
        watchChanges: true
        blockLoading: true
        onFileChanged: this.reload()
    }

    readonly property var colors: ({
            source: _colors.source,
            color1: _colors.color1,
            color2: _colors.color2,
            color3: _colors.color3,
            color4: _colors.color4,
            color5: _colors.color5,
            color6: _colors.color6,
            color7: _colors.color7,
            color8: _colors.color8,
            color9: _colors.color9,
            color10: _colors.color10,
            color11: _colors.color11,
            color12: _colors.color12,
            color13: _colors.color13,
            color14: _colors.color14,
            color15: _colors.color15,
            color16: _colors.color16,
            primary: _colors.color6,
            onPrimary: _colors.color16,
            bgBase: _colors.bgBase,
            bgSurface: _colors.bgSurface,
            bgElevated: _colors.bgElevated,
            bgOverlay: _colors.bgOverlay,
            borderDim: _colors.borderDim,
            borderMid: _colors.borderMid,
            borderFrame: ColorUtils.transparentize(_colors.white, 0.175),
            borderFrameMid: ColorUtils.transparentize(_colors.borderMid, 0.72),
            borderFrameDim: ColorUtils.transparentize(_colors.borderDim, 0.72),
            textMuted: ColorUtils.transparentize(_colors.textBright, 0.33),
            textSecondary: ColorUtils.transparentize(_colors.textBright, 0.53),
            textPrimary: ColorUtils.transparentize(_colors.textBright, 0.78),
            textBright: _colors.textBright,
            success: _colors.success,
            info: _colors.info,
            warning: _colors.warning,
            error: _colors.error,
            white: _colors.white,
            black: _colors.black,
            gray1: _colors.gray1,
            gray2: _colors.gray2,
            gray3: _colors.gray3,
            gray4: _colors.gray4,
            gray5: _colors.gray5,
            gray6: _colors.gray6,
            gray7: _colors.gray7,
            gray8: _colors.gray8,
            gray9: _colors.gray9,
            gray10: _colors.gray10,
            gray11: _colors.gray11,
            gray12: _colors.gray12,
            gray13: _colors.gray13,
            gray14: _colors.gray14,
            gray15: _colors.gray15,
            gray16: _colors.gray16
        })

    readonly property var fontFamilies: ({
            main: "Google Sans Flex",
            text: "Roboto",
            outfit: "Outfit",
            monospace: "JetBrainsMono NF",
            runde: "Open Runde",
            emoji: "Noto Color Emoji",
            material: "Material Symbols Sharp"
        })

    readonly property var fontPixelSizes: ({
            smallest: 10,
            smaller: 12,
            small: 14,
            normal: 16,
            datetime: 17,
            large: 18,
            larger: 20,
            huge: 22,
            hugeass: 24,
            giant: 128
        })

    readonly property var rounding: ({
            unsharpen: 4,
            unsharpenmore: 6,
            verysmall: 8,
            small: 10,
            normal: 12,
            large: 24,
            launcher: 32,
            verylarge: 32
        })

    readonly property var sizes: ({
            // Faixa contínua: a barra inteira tem barHeight e os segmentos
            // (os grupos com fundo sutil) ficam centrados nela com
            // barModuleBaseHeight. A folga de cada lado sai da diferença —
            // medida na referência: barra ~40, segmento ~30, folga ~5.
            barHeight: 40,
            barModuleBaseHeight: 30,
            // Recuo da faixa até o primeiro e o último segmento.
            barPaddingH: 10,
            // Vão entre segmentos vizinhos. Entre os três grupos não há vão:
            // eles são posicionados por âncora (esquerda / centro / direita).
            barSegmentGap: 6,
            // Raio dos cantos côncavos sob as duas pontas da barra.
            barCornerRadius: 12,
            // Largura estável da ilha de cotações. Não pode sair do conteúdo:
            // o bloco central é centrado na tela, e largura que muda a cada
            // atualização de preço arrastaria o relógio junto.
            barStocksEntryWidth: 180,
            barStocksMarqueeWidth: 420,
            // Tamanho das gavetas do grupo da direita.
            barTrayMenuWidth: 460,
            barTrayMenuHeight: 420,
            barAudioMenuWidth: 460,
            barAudioMenuHeight: 520,
            barScreenMenuWidth: 400,
            barScreenMenuHeight: 250,
            barCornerMenuWidth: 560,
            barCornerMenuHeight: 660,
            // Modo gamer: o botão que sobra e o menu dele.
            gamerButtonSize: 28,
            gamerMenuWidth: 320,
            gamerMenuHeight: 440,
            // Quadrado na quina superior direita que abre a gaveta do canto.
            // Pequeno de propósito: os ícones param a barPaddingH da borda, e
            // é a parede da tela que faz o cursor acertar.
            barHotCornerSize: 8,
            notificationPopupWidth: 460,
            notificationPopupHeight: 110
        })

    // Tempos que NÃO são animação, então não entram no animationSpeed: atraso
    // pra abrir no canto quente (curto demais e abre quando o mouse só passa)
    // e tolerância pra fechar ao sair (curta demais e fecha no meio do
    // caminho entre a gaveta e um submenu).
    readonly property var delays: ({
            hotCornerOpen: 200,
            hotCornerClose: 400,
            tooltip: 450
        })

    // Opacidades da barra. Ficam aqui porque quem decide se a transparência
    // entra é o GlobalSettings (transparentize/powersaver), lá no consumidor —
    // o Theme não pode depender dele sem virar dependência circular.
    readonly property var opacities: ({
            // Medido na referência: ~0,85 de alfa sobre o wallpaper.
            barBackground: 0.88,
            // O fundo do segmento é bem discreto: na referência ele levanta a
            // luminância da barra em ~5 de 255.
            barSegment: 0.45,
            barHover: 0.10
        })

    // ADAPTADO: fator global de velocidade das animações, a pedido do usuário —
    // "mais rápidas, quase sem atraso, mas ainda perceptíveis". 1.0 são os tempos
    // do upstream. Mexa só aqui: a tabela inteira abaixo é derivada dele, e as
    // relações entre os tempos (o closeHold do launcher, por exemplo, depende do
    // `faster`) continuam valendo em qualquer fator.
    readonly property real animationSpeed: 0.3

    readonly property var animations: ({
            duration: ({
                    instant: 0,
                    fastest: Math.round(50 * root.animationSpeed),
                    faster: Math.round(100 * root.animationSpeed),
                    fast: Math.round(150 * root.animationSpeed),
                    normal: Math.round(200 * root.animationSpeed),
                    standard: Math.round(250 * root.animationSpeed),
                    slow: Math.round(300 * root.animationSpeed),
                    slower: Math.round(350 * root.animationSpeed),
                    slowest: Math.round(400 * root.animationSpeed),
                    verySlow: Math.round(500 * root.animationSpeed),
                    long: Math.round(750 * root.animationSpeed),
                    veryLong: Math.round(1000 * root.animationSpeed),
                    extraLong: Math.round(1200 * root.animationSpeed)
                }),
            easing: ({
                    // x1
                    linear: Easing.Linear,
                    // x2
                    inQuad: Easing.InQuad,
                    outQuad: Easing.OutQuad,
                    inOutQuad: Easing.InOutQuad,
                    // x3
                    inCubic: Easing.InCubic,
                    outCubic: Easing.OutCubic,
                    inOutCubic: Easing.InOutCubic,
                    // x4
                    inQuart: Easing.InQuart,
                    outQuart: Easing.OutQuart,
                    inOutQuart: Easing.InOutQuart,
                    // x5
                    inQuint: Easing.InQuint,
                    outQuint: Easing.OutQuint,
                    inOutQuint: Easing.InOutQuint,
                    // circ
                    inCirc: Easing.InCirc,
                    outCirc: Easing.OutCirc,
                    inOutCirc: Easing.InOutCirc,
                    // expo
                    inExpo: Easing.InExpo,
                    outExpo: Easing.OutExpo,
                    inOutExpo: Easing.InOutExpo,
                    // back
                    inBack: Easing.InBack,
                    outBack: Easing.OutBack,
                    inOutBack: Easing.InOutBack
                })
        })
}

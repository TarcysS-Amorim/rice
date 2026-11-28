# A barra e os menus

Referência técnica da barra contínua e das gavetas que saem dela. Descreve o que o código faz hoje
(branch `centro-de-controle`) com detalhe suficiente pra reproduzir o efeito do zero.

Arquivos: `quickshell/surfaces/bar/Bar.qml`, `surfaces/bar/BarPopup.qml`,
`surfaces/bar/CornerMenu.qml`, `surfaces/bar/modules/BarModule.qml`,
`components/BarCorner.qml`, `components/BarTooltip.qml`, tokens em `Theme.qml`.

---

## 1. O modelo

**A barra é uma superfície só, e o menu é essa superfície esticando.** Não existe "painel flutuante
sobre a barra": o que desce é o mesmo material, na mesma cor e na mesma opacidade, emendado na
faixa por uma curva côncava. Toda decisão abaixo serve a isso.

Consequências que valem como regra:

- O menu nunca tem respiro, borda própria nem cor própria. Se precisar de um, é porque virou cartão.
- O menu sai **da boca do segmento clicado**, no tamanho dele, e se abre até o tamanho cheio.
- O segmento clicado **some por inteiro** enquanto o menu está aberto: o conteúdo desceu pra gaveta,
  e na faixa fica só a boca de onde ela saiu.
- Um menu aberto por vez. O estado é global: `GlobalStates.expandedBarModule` guarda o `name` do
  módulo aberto, ou `""`.

---

## 2. As camadas

Duas `PanelWindow` no `Bar.qml`, com papéis separados:

| Janela | Para quê |
|---|---|
| 1ª, ancorada no topo | **Só a zona exclusiva.** `implicitHeight` e `exclusiveZone` = `barHeight`, `mask: Region {}` (não recebe input), `visibleMask` vazio (não desenha). É ela que reserva o espaço no Hyprland. |
| 2ª (`rootSurface`), ancorada nos quatro lados | **Tudo que é desenhado.** `ExclusionMode.Ignore`. Cobre a tela inteira porque a gaveta e os cantos côncavos vivem fora da faixa. |

Dentro da 2ª, a ordem de empilhamento **é** a ordem de declaração:

```
revealArea        faixa de 1px no topo que revela a barra escondida (hideTopBar)
MouseArea         clique fora fecha o menu; só existe com algo aberto
background        a faixa + os dois cantos côncavos das pontas da tela
overlay           escurecimento do desktop (preto a 14%) quando há menu aberto
contentRow        os três grupos de segmentos
hotCorner         o quadrado da quina que abre o menu do canto (z: 101)
BarPopup          a gaveta + as duas emendas
BarTooltip        a etiqueta de hover
```

Input e foco:

- `mask`: sem menu aberto, a região clicável é só a faixa (`height: barHeight`); com menu aberto,
  a região vira o `contentRow` inteiro, pra que o clique fora chegue.
- `WlrKeyboardFocus.Exclusive` enquanto há menu aberto (e o monitor é o focado), senão `OnDemand`.
  **Exceção**: o menu do canto abre por hover, e um menu que aparece sozinho não pode tirar o
  teclado de quem está digitando — ele só entra em `Exclusive` depois que o mouse chega na gaveta.
  Vale só pra abertura por hover: pelo atalho ou pelo IPC o foco vem na hora, senão o `Esc` não
  fecharia.
- `Esc` fecha, tratado no `contentRow` e repetido no painel.

---

## 3. Os tokens

Nada de número solto nos módulos. Geometria em `Theme.sizes`, opacidade em `Theme.opacities`,
tempo em `Theme.animations.duration` (todos multiplicados por `animationSpeed`, hoje `0.3`).

| Token | Valor | De onde veio |
|---|---|---|
| `barHeight` | 40 | medido na referência (~40 na escala da tela de origem) |
| `barModuleBaseHeight` | 30 | altura do segmento; sobra 5 de folga em cima e embaixo |
| `barPaddingH` | 10 | recuo da faixa até o primeiro e o último segmento |
| `barSegmentGap` | 6 | vão entre segmentos vizinhos (entre os grupos não há: são por âncora) |
| `barCornerRadius` | 12 | raio dos cantos côncavos — os da tela **e** as emendas do menu |
| `opacities.barBackground` | 0.88 | medido: a referência tem ~0,85 de alfa sobre o wallpaper |
| `opacities.barSegment` | 0.45 | fundo do segmento, sutil (+5 de luminância sobre a faixa) |
| `opacities.barHover` | 0.10 | realce de hover, somado por cima do fundo do segmento |
| `rounding.large` | 24 | `popupRadius`: raio dos cantos de **baixo** da gaveta |
| `barTrayMenu*`, `barAudioMenu*`, `barScreenMenu*`, `barCornerMenu*` | — | tamanho de cada gaveta do grupo da direita |
| `barHotCornerSize` | 8 | o quadrado da quina que abre o menu do canto |
| `delays.hotCornerOpen` / `Close` | 200 / 400 ms | abrir e fechar do canto quente |
| `delays.tooltip` | 450 ms | atraso da etiqueta de hover |

`delays` é um grupo à parte de propósito: são tempos de **espera de
interação**, não de animação, e por isso não entram no `animationSpeed` — com o
fator 0,3 de hoje os 200 ms do canto virariam 60 e o menu abriria com o mouse
só passando.

Tempos em uso (valor bruto × 0,3):

| Onde | Duração | Easing |
|---|---|---|
| abrir/fechar a gaveta (`reveal`) | `verySlow` = 150 ms | `outExpo` |
| largura de segmento que muda sozinha | `slower` = 105 ms | `outBack` |
| fundo do segmento aparecendo/sumindo | `standard` = 75 ms | `outExpo` |
| conteúdo do segmento e hover | `normal` = 60 ms | `outExpo` |

Cores: `bgBase` para a faixa e a gaveta, `bgSurface` para o fundo do segmento, `textBright` para o
hover. Vêm do bnchroma, então trocar o wallpaper retinge tudo sem tocar em nada.

---

## 4. O segmento — `BarModule.qml`

É a base de todos os módulos da barra. **Só o segmento**: altura fixa, dentro de uma `Row`. Ele não
sabe onde o menu aparece.

Contrato:

```qml
property string name              // chave em GlobalStates.expandedBarModule
property int baseWidth            // largura do segmento; animada (slower/outBack)
property int expandedWidth        // tamanho do menu; lido pelo BarPopup
property int expandedHeight
property Component initialContent // o que fica na faixa
property Component expandedContent// o que desce na gaveta
property bool showSegment         // false = sem fundo de grupo (ícones de status)
property bool enableClickToExpand // false = o módulo trata o próprio clique
required property bool compactBar
readonly property real popupRadius// raio da moldura do menu, pro conteúdo encaixar
readonly property bool isExpanded // = GlobalStates.expandedBarModule === name
property bool isHovered
signal rightButtonClicked
```

Estrutura interna: um `StyledClippingRectangle` (pílula, `raio = altura/2`) com três filhos — o
retângulo de hover, o `Loader` do `initialContent` e a `MouseArea`.

Regras de desenho:

- Fundo visível só quando `showSegment && !compactBar && !isExpanded`. Em tela cheia os segmentos
  somem e sobra a faixa; com o menu aberto, some o segmento que o abriu.
- O conteúdo some com **`opacity: isExpanded ? 0 : 1`**, nunca com `visible`. Item invisível não
  recebe clique, e vários módulos tratam o clique dentro do próprio conteúdo (os ícones do centro de
  controle, o botão de mídia) — com opacidade zero eles somem da vista e continuam clicáveis, então
  fechar pelo mesmo lugar que abriu continua funcionando.
- **A largura fica.** O módulo continua ocupando o lugar dele com o menu aberto, senão os vizinhos
  andam. É também a largura da boca de onde a gaveta sai.

Clique (quando `enableClickToExpand`): esquerdo alterna `GlobalStates.expandedBarModule` entre o
`name` e `""`; direito emite `rightButtonClicked`.

### Como o Bar.qml monta os grupos

Três `Row` dentro do `contentRow`, com `spacing: barSegmentGap`:

- **esquerda**: `anchors.left`, margem `barPaddingH`
- **centro**: `anchors.horizontalCenter` — o bloco inteiro é centrado na tela, não cada módulo
- **direita**: `anchors.right`, margem `barPaddingH`

Módulo com largura instável no bloco central arrasta o resto do bloco junto. Por isso a ilha de
cotações tem largura por token (`barStocksEntryWidth`/`barStocksMarqueeWidth`) e não medida do
conteúdo: largura que mudasse a cada atualização de preço mexeria o relógio.

### O grupo da direita

Cinco módulos, todos com `showSegment: false` (ícones soltos na faixa), nesta ordem:

| Módulo | `name` | Clique | Gaveta |
|---|---|---|---|
| `Tray` | `tray` | abre | `SystrayPage` — esquerdo no ícone ativa o app e fecha a gaveta, direito mostra o menu dele |
| `Audio` | `audio` | abre | `AudioPage` — saídas, aplicações e entradas; clique define o padrão do Pipewire |
| `PowerProfileToggle` | `powerProfile` | **cicla** | nenhuma; o `expandedContent` existe só pro menu do canto |
| `Screen` | `screen` | abre | `ScreenPage` — um slider por monitor (DDC/CI) e o modo noturno |
| `ColorPicker` | `colorPicker` | **chama o hyprpicker** | nenhuma; o `expandedContent` é o histórico, só pro menu do canto |

Dois deles não abrem gaveta e mesmo assim têm `expandedContent`: é o que permite o menu do canto
montar tudo sem duplicar conteúdo.

O conta-gotas precisa de um cuidado de tempo: a barra escurece o desktop em 14% enquanto há gaveta
aberta, e a gaveta leva `verySlow` pra recolher. O hyprpicker lê o pixel como ele está, então é
disparado depois dos dois — o atraso sai dos tokens, via o `delay` que o `ColorPickerService.pick()`
já tinha.

### A etiqueta de hover

`BarTooltip` é uma etiqueta, não uma gaveta: desenhada na mesma superfície de tela cheia, com o
material da faixa, só com nada aberto. O módulo diz que está sob o mouse
(`GlobalStates.hoveredBarModule`, pelo `isHovered` e não pela `MouseArea`, porque vários módulos
tratam o próprio hover lá dentro) e o `Bar.qml`, que é quem conhece a posição, resolve o resto com a
mesma `moduleCenterX()` do popup.

---

## 5. A gaveta — `BarPopup.qml`

**Uma só pra barra inteira.** Recebe do `Bar.qml` o módulo ativo e o centro dele; lê
`expandedContent`, `expandedWidth` e `expandedHeight` desse módulo.

Isso funciona porque **`Component` captura o escopo onde foi declarado**: o `expandedContent` de um
módulo continua enxergando o `root` dele mesmo instanciado dentro do popup.

### O estado

```qml
readonly property bool open: activeModule !== null
property Item shown: null          // segura o módulo enquanto a animação de fechar corre
property real shownCenterX: 0      // e segura a posição dele junto
property real reveal: open ? 1 : 0 // 0 recolhida, 1 aberta
```

`shown` e `shownCenterX` são travas: sem elas o conteúdo sumiria no primeiro quadro do fechamento e
o painel escorregaria pro canto da tela no meio da animação. `shown` volta a `null` quando
`reveal` chega a 0 — é isso que mata o `Loader` e, com ele, os timers e gráficos de dentro.

### A geometria

```qml
readonly property real fullWidth  : shown ? shown.expandedWidth  : 0
readonly property real fullHeight : shown ? shown.expandedHeight : 0
readonly property real mouthWidth : shown ? shown.width          : 0   // a boca = o segmento

width  : mouthWidth + (fullWidth - mouthWidth) * reveal
height : fullHeight * reveal
x      : clamp(shownCenterX - width/2, edgeMargin, parent.width - width - edgeMargin)  // arredondado
y      : Theme.sizes.barHeight                                          // colado, sem respiro
```

- **Um escalar só (`reveal`) comanda os dois eixos.** Não é um `Behavior` em cada: além de largura e
  altura nunca saírem de passo, a geometria fica certa qualquer que seja a ordem em que `shown` e
  `open` chegam — se o `open` vier primeiro, o `reveal` começa a andar com tamanho zero e não se vê
  nada até o módulo chegar.
- **Nada anima no `x`.** Ele é recalculado a cada quadro a partir da largura animada, então a gaveta
  cresce centrada no módulo sozinha. Seguir o módulo com o menu aberto também sai de graça: quem move
  a âncora é a largura do próprio módulo, que já é animada, então o `x` recebe a mudança em passos
  pequenos.
- `edgeMargin` = `max(barPaddingH, joinRadius)`, porque a emenda mora fora do painel e precisa caber.

### A moldura

- Cantos: **topo reto** (`baseTopLeftRadius`/`baseTopRightRadius` = 0), baixo em `popupRadius`. Em
  cima o painel é a própria faixa descendo; a curva fica por conta da emenda, do lado de fora.
- Cor: exatamente a da faixa, pelo mesmo token (`bgBase` a `opacities.barBackground`).
- **Sem borda.** A faixa não tem, e um fio claro contornando só o painel o devolve pra categoria de
  cartão solto. Quem separa do desktop é a sombra.

### O conteúdo

```qml
Item {
    width:  panel.fullWidth               // tamanho cheio sempre
    height: panel.fullHeight
    x: Math.round((panel.width - width) / 2)   // centrado na largura animada
    Loader { anchors.fill: parent; sourceComponent: shown ? shown.expandedContent : null }
}
```

- **Tamanho cheio, preso no topo.** Quem revela é o corte do painel. Se o conteúdo seguisse a altura
  animada, os layouts de dentro recalculariam a cada quadro e o menu abriria *espremendo* em vez de
  *descobrindo*.
- **Centrado na horizontal**, não encostado à esquerda: assim é descoberto do meio pros lados e o
  centro dele fica parado na tela. Preso à esquerda, escorrega pro lado junto com a borda do painel
  enquanto ele cresce.
- O corte sai de graça: a `ClippingRectangle` captura o conteúdo num `ShaderEffectSource` do tamanho
  dela, então o que passa das bordas simplesmente não entra na textura.

### A gaveta do canto

Encostar o mouse na quina superior direita abre uma gaveta com tudo junto. Ela não é um mecanismo
novo: é o mesmo `BarPopup`, com **o grupo da direita inteiro no papel de segmento**.

Pra isso a `Row` do grupo ganha o contrato que o popup espera:

```qml
readonly property string name: "cornerMenu"
readonly property int expandedWidth:  Theme.sizes.barCornerMenuWidth
readonly property int expandedHeight: Theme.sizes.barCornerMenuHeight
readonly property real popupRadius: Theme.rounding.large
readonly property Component expandedContent: cornerMenuComponent
readonly property bool isExpanded: GlobalStates.expandedBarModule === name
opacity: isExpanded ? 0 : 1          // o grupo some, como um segmento someria
```

A boca passa a ser a largura do grupo (`width` da `Row`) — medido: 174 px, que é 5 ícones de 30
mais 4 vãos de 6 — e o centro sai da mesma `moduleCenterX()`, que por isso trata o caso "o item é o
próprio grupo" (sem isso a cadeia somaria o `contentRow.x` duas vezes; ver armadilha 4).

O conteúdo (`CornerMenu.qml`) é uma fileira de abas e uma área de página, de duas origens e sem
cópia: os cinco módulos entram trazendo cada um o `expandedContent` da própria gaveta, e o que saiu
da faixa (rede, bluetooth, notificações, atualizações) entra com as páginas do `controlcenter/`. A
gravação é uma aba que só existe gravando e cujo clique encerra a gravação.

Abrir por hover pede três cuidados que o clique não pede:

- **O gatilho é só a quina** (`barHotCornerSize`, 8 px) com `delays.hotCornerOpen` de atraso. Os
  ícones param a `barPaddingH` da borda, então não há sobreposição, e é a parede da tela que faz o
  cursor acertar um alvo desse tamanho. Desligado em tela cheia e com a barra escondida — aí quem
  manda no topo é a `revealArea`. As duas convivem porque nenhum dos `HoverHandler` bloqueia.
- **Fecha quando o mouse abandona canto + faixa + gaveta**, com `delays.hotCornerClose`. A faixa
  entra na conta porque o caminho do canto até a gaveta passa por cima dela: sem isso o menu
  fecharia no meio do trajeto.
- **O foco de teclado espera o mouse chegar**, e fica travado numa propriedade. Lido direto do
  hover, o foco voltaria pro app toda vez que o ponteiro subisse de volta pra barra.

---

## 6. A emenda — `BarCorner.qml`

Um quadrado de lado `r` com o quarto de círculo vazado: a casquinha entre a quina e o arco. Serve
pros dois lugares em que a barra precisa "derreter" em vez de terminar em quina —
**as pontas da tela** e **a descida pro menu**.

```qml
ShapePath {                       // CurveRenderer, antialiasing ligado
    startX: 0; startY: 0
    PathLine { x: 0; y: r }
    PathArc  { x: r; y: 0; radiusX: r; radiusY: r; direction: PathArc.Clockwise }
    PathLine { x: 0; y: 0 }
}
transform: Scale { origin.x: width/2; xScale: mirrored ? -1 : 1 }
```

A `direction` é a pegadinha: com os dois extremos a 90° e `radiusX == radiusY`, os dois arcos
candidatos têm o mesmo tamanho e só diferem no centro. Em `(0,0)` sai o quarto de **disco** — uma
bolinha pendurada na ponta. Em `(r,r)` sai a casquinha, que é o côncavo. Se aparecer bolinha, é só
inverter.

Nas pontas da tela: ancorado em `background.bottom`, à esquerda e (espelhado) à direita, na cor da
faixa. Fica fora da zona exclusiva, então janela passa por baixo.

Na emenda do menu, dentro do `BarPopup`:

```qml
x: atRight ? panel.x + panel.width : panel.x - width   // FORA do painel, encostado
y: panel.y
width:  joinRadius
height: Math.min(joinRadius, panel.height)             // acompanha a gaveta
clip: true
BarCorner { cornerRadius: joinRadius; fillColor: joinColor; mirrored: !atRight }
```

`joinColor` vem do `Bar.qml` como `background.color` — é a cor da faixa, inclusive a opacidade.

---

## 7. Uma abertura, quadro a quadro

Clique no segmento → `GlobalStates.expandedBarModule = name`. Daí, em paralelo:

| | 0 ms | meio | 150 ms |
|---|---|---|---|
| conteúdo do segmento | opacidade 1 | sumindo (60 ms) | 0 |
| fundo do segmento | visível | sumindo (75 ms) | transparente, largura mantida |
| gaveta | `boca × 0` | cresce nos dois eixos, centrada | `cheia` |
| emendas | 0 de altura | descem e afastam com as bordas | `joinRadius` cheio |
| desktop | limpo | escurecendo | preto a 14% |

Medido na abertura do clima (segmento de 58, menu de 290×470), o `reveal` com `outExpo`:

```
58×0  →  152×190  →  266×421  →  290×470
```

com o centro parado em 2089 px o tempo todo. Fechar é o mesmo ao contrário, e só quando chega em
`reveal == 0` o conteúdo é destruído.

---

## 8. Armadilhas

Tudo aqui já aconteceu e já foi corrigido. Replicar sem cair de novo:

1. **Não anime o `x` do painel.** Recolhido a largura é 0, então o `x` fica parado no centro do
   módulo anterior — e a abertura arrasta o painel de lá até a âncora nova, atravessando a tela.
2. **Não anime largura e altura em `Behavior` separados.** Elas saem de passo, e a ordem em que
   `shown` e `open` chegam varia: dá pra perder a animação inteira. Um escalar, dois eixos.
3. **A âncora passa por zero.** Entre fechar um módulo e abrir outro o `activeModule` vai a `null`
   e o centro calculado vai a 0 junto. Sem guarda (`if (anchorCenterX > 0)`), o painel é posicionado
   nesse zero por uma passada de binding antes do valor bom chegar.
4. **`mapToItem` não serve pra âncora.** Não é property: o binding não reavalia quando um vizinho
   muda de largura e empurra o módulo — o que acontece toda vez que a mídia vira visualizer. Use a
   cadeia explícita (`contentRow.x + grupo.x + módulo.x + largura/2`), que é toda de properties.
5. **Casquinha por cima do painel soma opacidade.** Duas camadas de 88% empilhadas ficam mais
   escuras que uma, e aparece um crescente escuro no canto. A emenda mora **fora**.
6. **Casquinha preenchendo o vão + canto arredondado, na mesma cor, dão o canto quadrado.** É
   geometria que se cancela: a casquinha é exatamente o complemento do arco. Se os dois têm a mesma
   cor, não desenhe nenhum dos dois — o resultado é o canto reto.
7. **Duas bordas suavizadas encostando deixam uma fresta.** Cada uma fica semitransparente na
   emenda, e o desktop aparece por ela como um fio claro. Encoste só por arestas retas em coordenada
   inteira (que não têm suavização) ou sobreponha de verdade.
8. **`opacity`, não `visible`,** pra esconder conteúdo que ainda precisa receber clique.
9. **Conteúdo preso à esquerda escorrega** quando o painel cresce; **conteúdo seguindo a altura
   animada espreme**. Centrado em x, cheio em y.
10. **Cuidado com alfas diferentes.** Enquanto a gaveta foi `0.72` contra os `0.88` da faixa, a
    emenda aparecia como diferença de tom sobre qualquer janela clara.
11. **Menu que abre por hover não pode pegar o teclado ao abrir** — tira o foco de quem está
    digitando sem que ninguém tenha pedido nada. Mas a regra vale só pra abertura por hover: aberto
    pelo atalho, sem foco o `Esc` não fecha.
12. **Tempo de espera de interação não é duração de animação.** Se entrar em
    `animations.duration`, o `animationSpeed` multiplica junto e o atraso do canto quente vira um
    gatilho de passagem. Por isso o grupo `delays` é separado.
13. **Lista de nomes copiada em vários arquivos vira módulo que não abre.** A dos módulos abríveis
    estava em três lugares (duas funções do `GlobalIpc`, uma do `GlobalShortcuts`); o módulo novo
    funcionava na barra e era rejeitado pelo IPC. Hoje é `GlobalStates.barModules`, fonte única.

---

## 9. Como verificar

O desktop atrapalha mais do que ajuda: a barra é translúcida, então o que está atrás muda a
luminância de tudo e dois prints seguidos não são comparáveis.

- **Animação não se mede com `grim`.** Uma captura de 3440×1440 demora mais que os 150 ms da
  transição — os prints pegam sempre o estado final. Instrumente a geometria
  (`onWidthChanged: console.warn(...)`) e leia o log; é lá que se vê se há quadros intermediários.
- **`console.log` não aparece.** O Quickshell filtra debug. Use `console.warn`.
- **Leia o log com `qs log -i <id> -t N`**, e `qs log -i <id> -f` pra capturar uma sequência inteira
  sem o histórico atrapalhar. O id sai de `qs list`.
- **Dispare os menus por IPC** em vez de clicar: `qs ipc -i <id> call bar openModule <name>` e
  `closeModule`.
- **`hyprctl dispatch movecursor` não testa hover**: teleporta o cursor sem gerar evento de ponteiro
  pra superfície. Confirmado por teste diferencial duas vezes. Hover só com o usuário.
- **Pra defeito de um pixel, peça o print ao usuário.** Na imagem dele o defeito está congelado,
  com o fundo que o revelou. Foi assim que o crescente escuro do canto foi diagnosticado, depois de
  duas leituras erradas em capturas minhas.
- A zona exclusiva se confere em `hyprctl -j monitors` → `reserved` deve ser `[0, barHeight, 0, 0]`.

---

## 10. Ordem de montagem, do zero

1. Tokens no tema (geometria, opacidade, tempo). Nada de número solto depois.
2. `BarCorner`: o quarto de círculo vazado. Confira a direção do arco antes de seguir.
3. A faixa: `PanelWindow` da zona exclusiva + `PanelWindow` de tela cheia com o `background` colado
   no topo e nas laterais, mais os dois cantos nas pontas.
4. `BarModule`: o segmento, com `initialContent`, o fundo sutil, o hover e o clique que alterna o
   estado global. Sem nenhuma noção de menu.
5. Os três grupos no `contentRow` e o cálculo do centro do módulo ativo.
6. `BarPopup`: o `reveal`, a geometria derivada dele, o conteúdo centrado em tamanho cheio.
7. As duas emendas, fora do painel.
8. Por último, o esvaziamento do segmento aberto (`opacity` no conteúdo, fundo transparente).

Dá pra parar no passo 6 e já ter uma gaveta funcional; 7 e 8 são o que faz ela parecer parte da
barra em vez de um painel preso nela.

# Seletor de wallpaper em paralelogramo

Referência visual: `referencia/17-seletor-carrossel.jpg` até `20-seletor-cidade.jpg`, frames do vídeo
do post no r/unixporn. Os prints do protótipo já testado estão em `componentes/seletor-wallpaper/prints/`.

## Origem e licença

- **Original:** skwd-wall **v1**, do liixini, branch `v1` de github.com/liixini/skwd-wall, licença **MIT**. Arquivos de origem: `qml/wallpaper/SliceDelegate.qml`, `WallpaperSelector.qml` e `ColorFilterStrip.qml`.
- **Não usar a v2:** é um app em Rust que desenha o wallpaper sozinho (substituiria o awww e o pipeline do matugen), só instala no NixOS via flake e o próprio autor cita problemas com NixOS e symlinks.
- **Licença no código adaptado:** os componentes trazem o crédito no cabeçalho. Mantenha `LICENSE-skwd-wall-MIT.txt` junto deles: a MIT exige o aviso de copyright, e ela é compatível com o GPL-3.0 do projeto.

## O que já está pronto em `componentes/seletor-wallpaper/`

São componentes em **QtQuick puro** (sem imports do Quickshell), testados com Qt 6.12 e OpenGL:

| Arquivo | O que faz |
|---|---|
| `SliceCard.qml` | Um card em paralelogramo: máscara (Shape + MultiEffect), sombra, borda na cor de destaque quando é o atual, escurecimento de 40% nos outros, selo com o tipo do arquivo, nome no card aberto, clique só dentro do paralelogramo, abertura animada (350 ms). |
| `SliceCarousel.qml` | `ListView` horizontal com o card atual sempre no centro e as fatias sumindo nas pontas. Teclado: ←/→ ou H/L, Shift (anda 5), Home/End, Enter (sinal `applied(item, index)`), Esc (sinal `cancelled()`). Roda do mouse anda um card por vez. |
| `HueStrip.qml` | Filtro: 12 matizes + cinza. `selectedValue` vale -1 (sem filtro), 0–11 (matiz) ou 99 (cinza); clicar de novo limpa. |
| `wallwatch_hue.py` | `hue_bucket()` (cor média em HSL → grupo) e `buckets_for()` (com cache por mtime da miniatura). Testado: cerca de 34 ms com cache em 30 imagens, e nome com espaço/aspas não quebra. |
| `teste/` | `preview.qml` + `render.py`: renderiza o carrossel fora do Quickshell, simulando teclado e filtro. |

**Modelo esperado por item:** `{ image, thumb, title, ext, bucket }`.

**Medidas do original** (tela 1080p): `sliceHeight` 520, `expandedWidth` 924, `sliceWidth` 135, `sliceSpacing` -30, `skew` 35.

## Integração no shell portado (Fase 4b, depois do launcher)

1. **Copiar os 3 `.qml`** pra `quickshell/surfaces/wallpaperselector/` (com o `LICENSE-skwd-wall-MIT.txt`).

2. **Criar `WallpaperSelector.qml`** nessa pasta, seguindo o padrão do `surfaces/alttab/AltTabSwitcher.qml`:
   - `PanelWindow` transparente, nas 4 bordas, `WlrLayershell.layer: WlrLayer.Overlay`, `keyboardFocus: WlrKeyboardFocus.Exclusive`, `exclusionMode: ExclusionMode.Ignore`.
   - Fundo escurecido (`Theme.colors.bgBase` com uns 45% de opacidade), clicável pra fechar.
   - Uma pílula no topo com, nesta ordem:
     - o `HueStrip`;
     - as bolinhas de cor de destaque (reaproveitar `surfaces/launcher/pages/components/AccentDots.qml`, já adaptado pelo `docs/MATUGEN.md`);
     - o contador `n/total`.
   - O `SliceCarousel` no centro. Ao abrir, `currentIndex` = `WallpaperService.indexOfCurrentWallpaper()`, e o foco vai pro carrossel (`forceActiveFocus()`).
   - **Cores:**
     - `accent` = `Theme.colors.primary`;
     - `textColor` = `Theme.colors.textBright`;
     - `badgeBg` = `bgBase` translúcido;
     - `fontFamily` = `Theme.fontFamilies.main`;
     - `bgColor` do HueStrip = `Theme.colors.bgBase`.
   - **Medidas proporcionais à altura da tela**, porque reproduzem exatamente o original em 1080p e escalam no ultrawide:
     ```qml
     sliceHeight: Math.round(screen.height * 0.48)
     expandedWidth: Math.round(sliceHeight * 16 / 9)
     sliceWidth: Math.round(sliceHeight * 0.26)
     skew: Math.round(sliceHeight * 0.067)
     sliceSpacing: -Math.round(sliceWidth * 0.22)
     ```

3. **`WallpaperService.qml`:**
   - nova propriedade `hueFilter: -1`;
   - `filteredWallpapers` também filtra por `wp.bucket === hueFilter` quando `hueFilter >= 0`;
   - nos `items`, incluir `ext` e `bucket`. O `thumb` vem de `wp.thumbnail`.

4. **`scripts/wallwatch`:** colar `hue_bucket`/`buckets_for` de `wallwatch_hue.py`. Na `update_json_file`:
   - montar `{stem: cache_file}` das miniaturas;
   - chamar `buckets_for(thumbs, CACHE_DIR.parent / "wallpaper-hues.json")`;
   - incluir `"bucket"` em cada item do `wallpapers.json`.

5. **Aplicar:** `onApplied` chama `WallpaperService.primaryAction(item)` (que roda o `select-wallpaper` → awww + matugen) e fecha. `onCancelled` só fecha.
   - **Corrigir no upstream:** `secondaryAction` monta `sh -c` interpolando o caminho (`select-wallpaper ${wp.image}`). Um nome com espaço quebra, e um nome malicioso executa comando. Troque por argv: `Quickshell.execDetached(["sh", "-c", '"$BN_SCRIPTS/select-wallpaper" "$1"', "sh", wp.image])`.

6. **Abrir:**
   - `QsShortcut { name: "wallpaper-selector" }` em `GlobalShortcuts.qml` + função IPC `toggle`;
   - no `keybindings.lua`, `SUPER + W` passa a chamar `hl.dsp.global("quickshell:wallpaper-selector")`;
   - a página de wallpaper antiga do launcher fica acessível pelo launcher, como alternativa.

7. **Desempenho (iGPU):** cada card visível usa uma camada com máscara (uns 12 ao mesmo tempo).
   - Meça com o seletor aberto e navegando (meta: animação fluida, `qs` voltando a menos de 2% de CPU depois de fechar).
   - Com o powersaver ligado (`GlobalSettings.isPowerSaverEnabled`), troque a máscara por cards retos (`layer.enabled: false`) e `animDuration` 200.

## Como testar

- **Componentes isolados** (sem Quickshell), num `nix-shell` com PySide6 e Pillow:
  ```
  nix-shell -p python3Packages.pyside6 python3Packages.pillow --run "THUMBS=~/.cache/bnsplit/wallpaper-thumbnails python3 componentes/seletor-wallpaper/teste/render.py"
  ```
  Ele gera 4 prints em `teste/`. Compare com `prints/`.

- **No shell:** `qs ipc call wallpaper-selector toggle`, ou SUPER+W.

**Aceite:**
- visual igual às refs 17–20;
- o card atual fica centralizado e as fatias somem nas pontas;
- o filtro por cor reduz a lista e o contador acompanha;
- Enter aplica (wallpaper troca e a barra retinge pelo matugen), Esc fecha;
- abre no wallpaper atual;
- arquivo com espaço no nome funciona.

## Fora do escopo (só se o usuário pedir)

Prévia de vídeo, "virar" o card pra ver tags, tags com Ollama, Wallhaven/Steam e os outros modos de visualização (grade, hexágono).

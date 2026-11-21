> **ARQUIVADO (D13, 2026-11-21).** O projeto ficou com o **bnchroma**, que já estava
> empacotado e funcionando desde a Fase 3. Este documento e os arquivos em
> `arquivo/matugen/` são só a avaliação da alternativa, guardados caso ela volte.
> Nada aqui está em uso.
>
> Bloqueio prático na época: o canal trazia o matugen **4.0.0**, sem a flag
> `--show-source-colors` que as bolinhas de cor de destaque precisam.

# Cores com matugen (no lugar do bnchroma)

## Por quê

- O matugen já está no nixpkgs: sem binário próprio pra empacotar, mantido e muito usado.
- Os papéis do Material You (`primary`, `surface_container`, …) ficam disponíveis pra ajustes futuros.

## O que já está pronto em `matugen/`

Testado com o matugen 4.2.0 (binário oficial):

- `config.toml`: templates, saídas e hooks.
- `vars.json`: as cores fixas do upstream (fundos `#131313`/`#1A1A1A`/`#222222`, bordas, textos, status). As versões `*_rgb` existem pro CSS do GTK.
- `templates/`: conversões dos templates do bnchroma.
  - `quickshell.json`, que gera `~/.config/quickshell/store/colors.json` com **todas** as chaves que o `Theme.qml` lê;
  - `kitty.conf`;
  - `gtk-solid.css` e `gtk-xray.css` (GTK 3 e 4);
  - `main-color`.

**Equivalência:** `color1`…`color16` usam o mesmo degradê do bnchroma: luminosidade HSL de 2,5% a 100% em 16 passos, a partir da cor de origem, via `set_lightness`. Comparado com o algoritmo do bnchroma em 3 cores diferentes, a diferença foi **0** em todos os canais.

A única diferença é **quais cores de origem são oferecidas**. O matugen dá até 4 candidatas (pela pontuação do Material You); o bnchroma dava 8.

## Pegadinhas (todas testadas)

1. **Sempre passe `--source-color-index`.** Sem ele e sem terminal, o matugen sai com erro e não gera nada.
2. **O índice vai de 0 a 3.** O 4 é rejeitado na hora. Um índice maior que o número de candidatas também dá erro e não atualiza nada, então **limite o índice** antes de chamar.
3. **`caching = false` é obrigatório.** Com cache ligado, trocar o índice não mudava a cor gerada.
4. **O matugen não escreve em arquivo somente leitura.** Nenhuma saída dele pode vir do home-manager (store do Nix).
5. **`--show-source-colors` imprime uma cor hex por linha.** É o mesmo formato do `~/.cache/bnchroma/colors` do upstream.
6. **WebP sem extensão** (o `wallpaper-webp` do upstream) funciona.
7. **Desempenho:** cerca de 80 ms pra aplicar o tema e 45 ms pra listar as candidatas, numa imagem 1920x1080.

## As 3 mudanças no código portado

### 1. `scripts/select-wallpaper`: trocar a `apply_colors`

Função testada, com o índice limitado:

```bash
apply_colors() {
  local IMG="$CACHE_DIR/wallpaper-webp" N IDX COUNT
  [[ -f "$STATE_DIR/color-number" ]] || echo 1 >"$STATE_DIR/color-number"
  read -r N <"$STATE_DIR/color-number"   # 1-based, igual ao upstream
  matugen image "$IMG" --show-source-colors >"$CACHE_DIR/accent-colors"
  COUNT=$(grep -c '^#' "$CACHE_DIR/accent-colors")
  (( COUNT > 4 )) && COUNT=4             # o matugen só aceita índice 0..3
  (( COUNT < 1 )) && COUNT=1
  IDX=$(( N - 1 ))
  (( IDX >= COUNT )) && IDX=$(( COUNT - 1 ))
  (( IDX < 0 )) && IDX=0
  matugen image "$IMG" -m dark --source-color-index "$IDX" -q
}
```

Na `refresh_colors`, apague a linha do `plasma-apply-colorscheme` (não tem KDE). O `recolor-adwaita` continua lendo `~/.cache/bnsplit/main-color`, que o matugen gera.

### 2. `quickshell/Paths.qml`

```qml
readonly property string wallpaperColorsFile: cache + "/bnsplit/accent-colors"
```

### 3. Bolinhas de cor do launcher de wallpapers

- **`services/WallpaperService.qml`**: filtrar linhas vazias e limitar a 4:
  ```qml
  property var accentColors: colorsFile.text().split("\n").filter(c => c.startsWith("#")).slice(0, 4)
  ```
- **`surfaces/launcher/pages/components/AccentDots.qml`**: trocar `model: 8` por:
  ```qml
  model: WallpaperService.accentColors.length
  ```

## Como testar

```
matugen image ~/rice/assets/default-wallpaper -m dark --source-color-index 0 && jq -r '.source, .color6, .bgBase' ~/.config/quickshell/store/colors.json
```

A barra deve retingir sozinha, porque o `Theme.qml` observa o arquivo. Depois, teste as bolinhas no launcher de wallpapers (`SUPER+W`): cada uma deve trocar a cor de destaque.

## Ajustes opcionais (só se o usuário pedir)

- **Destaque mais discreto:** acrescentar `| set_saturation: 40` antes do `set_lightness` no degradê do `quickshell.json`.
- **Fundos tingidos pelo wallpaper**, em vez do cinza neutro: trocar `bgSurface`/`bgElevated` no `quickshell.json` por `{{ colors.surface_container.default.hex }}` / `{{ colors.surface_container_high.default.hex }}`.
  - Isso é menos fiel ao vídeo.
  - Nesse caso, o `-t` (tipo de esquema) passa a importar: `scheme-neutral` ou `scheme-monochrome` combinam com o minimalista escuro.

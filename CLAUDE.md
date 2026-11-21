# Rice Quickshell — port do bnsplits/dotfiles pro NixOS

Você (Claude Code) é o executor deste projeto. O dono é o Tarcys: fala português do Brasil,
prefere respostas curtas e diretas e comandos em uma linha só.

## Objetivo

Reproduzir no NixOS o desktop do vídeo de referência: o shell em Quickshell do
[bnsplits/dotfiles](https://github.com/bnsplits/dotfiles), com barra em pílulas, launcher com páginas,
centro de controle, notificações, OSD, alt-tab com prévias, tela de bloqueio, relógio no desktop e
cores tiradas do wallpaper. Aqui as cores vêm do **matugen**, no lugar do bnchroma do original (detalhes em `docs/MATUGEN.md`).

A estratégia é **portar, não reescrever**: copiar o código do upstream e adaptar ao NixOS, peça por peça.

O plano em fases está em `docs/PLANO.md`. Siga uma fase por vez.
Docs de apoio: `docs/MATUGEN.md` (cores) e `docs/SELETOR-WALLPAPER.md` (seletor de wallpaper).

## Ambiente do usuário

- **PC:** Ryzen 5 5600GT com vídeo integrado AMD (RADV/Vulkan), 32 GB de RAM. Ele joga nesse iGPU, então desempenho importa.
- **Sistema:** NixOS com **home-manager sem flakes**. Não presuma se o HM é standalone ou módulo do NixOS: descubra na Fase 0.
- **Hyprland:** configurado em **Lua** (`wayland.windowManager.hyprland.configType = "lua"`, `package = null`, `portalPackage = null`). A versão você checa com `hyprctl version`.
- **Rice atual:** um `rice.nix` com Waybar, fuzzel, mako, hyprpaper, hyprlock, hypridle, kitty, cursor Bibata e GTK adw-gtk3-dark. Ele vai ser substituído pelo que este projeto entregar.
- **Terminal:** kitty. **Teclado:** provavelmente ABNT2 (`br`), mas confirme com o usuário.

## Fonte original (upstream)

- Repo `bnsplits/dotfiles`, commit fixo `5b401d3eb3b50014e53a20cae03a6541e5f135c9`, licença **GPL-3.0**. Feito só pra Arch (pacman/yay).
- `upstream/files/home/.config/quickshell/`: cerca de 27 mil linhas de QML e 4,7 mil de scripts.
  - `shell.qml` concentra as pragmas (QApplication, RHI Vulkan, ícones Papirus-Dark) e os singletons `Global*`.
  - `Theme.qml` lê `store/colors.json`. No original quem gera é o bnchroma; aqui é o matugen. `Paths.qml` centraliza os caminhos.
  - As pastas principais são `services/` e `surfaces/` (bar, launcher, osd, notifications, lock, capture, alttab, desktop, polkit, dialog).
- `upstream/files/home/.config/hypr/hyprland/lua/`: config do Hyprland em Lua modular. Ela lê JSONs em `~/.config/hypr/hyprland/json/`, que o Quickshell grava.
- `upstream/files/home/.config/bnchroma/`: templates de cor do original. **Já foram convertidos pro matugen** em `matugen/`; use só como consulta.
- `upstream/files/home/.local/share/bnsplit/scripts/`: scripts auxiliares (select-wallpaper, wallwatch, qs-nothp…), usados via `$BN_SCRIPTS`.
- **bnclip** (commit `adef78ab2bfdf863150840474d5edb076d4bedc4`, Rust, github.com/bnsplits/bnclip): compile do código-fonte.
- **bnchroma não é usado.** O matugen (`pkgs.matugen`, versão 4.2.0 ou maior) substitui ele.
- O upstream usa `quickshell-git`; o nixpkgs tem a 0.3.2. A 0.3.2 já tem Networking, Bluetooth, Polkit, Pam, Greetd, Mpris, Notifications, UPower e SystemTray. Diferenças de API aparecem no log: corrija o QML ou proponha outra versão.

## Estrutura deste repo (`~/rice`)

```
CLAUDE.md           este arquivo
docs/PLANO.md       fases, mapa de adaptação, critérios de aceite
docs/ESTADO.md      você mantém: versões detectadas, decisões, pendências
referencia/         frames dos vídeos (00–16: shell; 17–20: seletor de wallpaper)
componentes/        peças prontas e testadas (seletor-wallpaper/: carrossel em paralelogramo, MIT)
upstream/           clone do original no commit fixo (só leitura, fora do git deste repo)
nix/rice.nix        módulo home-manager (substitui o rice.nix antigo)
nix/pkgs/           bnclip.nix
quickshell/         o shell portado
hypr/hyprland/lua/  módulos Lua do Hyprland portados
matugen/            config.toml + vars.json + templates (já prontos e testados com o matugen 4.2.0)
scripts/            scripts auxiliares portados ($BN_SCRIPTS)
assets/             fontes, tema GTK bn-adw, ícones, wallpaper padrão
```

As pastas `quickshell/`, `hypr/hyprland/`, `matugen/` e `scripts/` entram no `$HOME` via
`config.lib.file.mkOutOfStoreSymlink` apontando pro repo. Assim ficam editáveis ao vivo e graváveis:
o Quickshell recarrega sozinho, e o matugen escreve em `quickshell/store/colors.json`.
O matugen **se recusa a escrever em arquivo somente leitura**, então nenhuma saída dele pode ser gerenciada pelo HM.

Coloque no `.gitignore` tudo que é gerado em runtime: `quickshell/store/colors.json`,
`assets/themes/bn-adw/gtk-*/colors-*.css` (o matugen gera), `hypr/hyprland/json/` e `upstream/`.

## Regras de trabalho

1. **Uma fase por vez.** Ao fim de cada fase: atualize o `docs/ESTADO.md`, faça um resumo curto e diga ao usuário o que ele precisa testar. Depois **pare e espere o OK**.
2. **Nunca rode** `sudo`, `nixos-rebuild switch`, `home-manager switch` ou troca de canal sem pedir. Pode rodar à vontade:
   - `nix-instantiate --parse`
   - `home-manager build` (ou `nixos-rebuild build`)
   - `nix-build`
   - `quickshell`/`qs`
   - `hyprctl`, para leitura e `reload`
3. **Valide antes de aplicar:**
   - `.nix`: `nix-instantiate --parse`, depois o `build`.
   - Lua do Hyprland: `Hyprland --verify-config` (confirme a flag em `Hyprland --help`) antes do `hyprctl reload`.
   - QML: `qs -p ~/rice/quickshell`, lendo o log até não sobrar erro.
4. **Compare o visual com a referência.** Tire print com `grim` e compare com `referencia/*.jpg` e com as screenshots em `upstream/assets/screenshot-*.png` (1920x1080, mais nítidas que o vídeo). Abra as imagens com a sua ferramenta de leitura.
5. **Nada de Arch.** Não execute `upstream/setup` nem nada que chame pacman, yay ou checkupdates. **Nunca use os binários ELF** de `upstream/files/root/usr/bin/`: são pré-compilados, sem procedência, e não rodam no NixOS.
6. **NixOS:**
   - Shebangs sempre como `#!/usr/bin/env bash` ou `#!/usr/bin/env python3`.
   - Nada de `/usr/bin/…`, `/usr/lib/…` ou `/bin/bash` em caminhos.
   - Toda dependência é declarada em `nix/rice.nix`. O que for de sistema vai pra uma lista em `docs/ESTADO.md`, que o usuário aplica no `configuration.nix`.
7. **Segredos** (chaves de Wallhaven/Unsplash, token do Todoist) ficam fora do repo e **fora da linha de comando**, porque `--apikey` em argv aparece no `ps`. Leia de arquivo (`~/.config/rice/secrets/*`, chmod 600) ou de variável de ambiente.
8. **Desempenho:** o modo powersaver do upstream tem que funcionar, desligando blur e sombra pra jogar. A meta é o `qs` ficar abaixo de 2% de CPU em repouso.
9. **Licença:** mantenha o GPL-3.0 do upstream (`LICENSE` na raiz) e o crédito ao bnsplits no README.
10. **Commits pequenos**, um por item do plano, com mensagem em pt-BR.
11. **Em dúvida, pergunte em uma frase.** Não adivinhe preferência visual.

# Plano — port do shell bnsplits pro NixOS

Cada fase termina com: `docs/ESTADO.md` atualizado, commit(s) e um resumo pro usuário testar.
Depois disso, **pare e espere o OK**.

Os nomes de atributos do nixpkgs abaixo são palpites. Confirme cada um com
`nix-instantiate --eval -E '(import <nixpkgs> {}).NOME.version'` antes de usar.

---

## Mapa de adaptação (upstream Arch → NixOS)

| No upstream | O que fazer aqui |
|---|---|
| `setup` (pacman/yay, rsync pro `/`) | Não usar. Dependências viram `home.packages` em `nix/rice.nix`, mais uma lista de sistema em `docs/ESTADO.md`. |
| `files/root/usr/bin/bnchroma`, `bnclip` (ELF) | Ignorar os dois binários. Empacotar só o **bnclip** do código-fonte com `rustPlatform.buildRustPackage` + `fetchFromGitHub` no commit fixo (hashes via `lib.fakeHash`, depois corrigir). |
| bnchroma (cores do wallpaper) | Trocar pelo **matugen** (`pkgs.matugen` ≥ 4.2.0). Config e templates já prontos em `matugen/`. Ver `docs/MATUGEN.md`. |
| `quickshell-git` (AUR) | Usar `pkgs.quickshell` (0.3.2) com override: `buildInputs = o.buildInputs ++ [ pkgs.qt6.qt5compat ]`, por causa do `Qt5Compat.GraphicalEffects`. Só proponha a versão git se o log provar que falta API. |
| `awww` / `awww-daemon` | `pkgs.awww` se existir; senão `pkgs.swww` com os comandos ajustados. O upstream só usa `awww img --transition-type none`. |
| `UpdateService` / `system_update.sh` / página Updates (pacman, yay, `/var/lib/pacman`, `pkexec rm db.lck`) | Remover. Opcional: trocar por info só leitura (data do canal, geração do HM). **Perguntar ao usuário.** |
| `bnpkgi` / `bnpkgr` (instala/remove pacote) | Remover. |
| autostart: `/usr/lib/xdg-desktop-portal`, `/usr/lib/gsd-rfkill` | Remover: o `programs.hyprland` do NixOS já cuida dos portais. |
| autostart: kdeconnect, geary, tmux env, todoist daemon | Remover, ou deixar comentado como opcional. |
| `wl-paste --watch … bnclip store` | Manter, apontando pro bnclip empacotado. |
| `inotifywait … hyprland/json … hyprctl reload` | Manter (`inotify-tools`). |
| `$BN_SCRIPTS` | Definir no `env.lua` do Hyprland e em `home.sessionVariables` como `~/rice/scripts`. |
| Shebangs `#!/bin/bash`, `#!/usr/bin/bash`, `/usr/bin/jq` | `#!/usr/bin/env bash`; `jq` pelo PATH. |
| `greeter_fetcher.py` (`/usr/share/wayland-sessions`) | Só se o greeter entrar (Fase 7): usar `/run/current-system/sw/share/wayland-sessions`. |
| Scripts Python (requests, watchdog, pillow, dbus, gobject, opencv, psutil) | `python3.withPackages` com `requests watchdog pillow dbus-python pygobject3 opencv4 psutil`. Plugin JXL: verificar. |
| Fontes do repo (Google Sans Flex, Outfit, Open Runde, Rubik…) | Copiar as usadas pelo `Theme.qml` pra `assets/fonts` e expor via `home.file`/fontconfig. Do nixpkgs: `material-symbols`, `roboto`, `noto-fonts-color-emoji`, `nerd-fonts.jetbrains-mono`. |
| Ícones/cursor: Papirus-Dark, MoreWaita, Adwaita, Bibata | `papirus-icon-theme`, `morewaita-icon-theme`, `adwaita-icon-theme`, `bibata-cursors`. |
| Tema GTK `bn-adw` + `recolor-adwaita` | `assets/themes/bn-adw` via `mkOutOfStoreSymlink` em `~/.themes/bn-adw`, porque o matugen reescreve as cores. Remover o `gtk.theme` adw-gtk3 do rice antigo. |
| kitty `colors.conf` | Manter `programs.kitty` no HM com `extraConfig = "include colors.conf"`. O matugen grava `~/.config/kitty/colors.conf`, que não pode ser gerenciado pelo HM. |
| Templates de ghostty, wezterm, obsidian, qt, cava e hypr (`colors.conf` só servia ao hyprlock) | Já ficaram de fora do `matugen/config.toml`. Só converter se o usuário pedir. |
| `gpu-screen-recorder` (gravação de tela) | De sistema: `programs.gpu-screen-recorder.enable = true;` (vai pra lista). |
| `ddcutil` (brilho de monitor externo) | De sistema: `hardware.i2c.enable = true;` + usuário no grupo `i2c` (vai pra lista). |
| Clima: `ip-api.com` por **HTTP sem TLS** | Trocar por coordenadas fixas numa configuração, ou por geoclue (`services.geoclue2`). Perguntar. |
| `lens.sh --legacy` (sobe print no uguu.se, host público) | Remover o modo legacy. Fica só o POST direto pro Google Lens. |
| `--apikey` em argv (Wallhaven/Unsplash) | Ler a chave de arquivo ou variável de ambiente dentro do `wallpaper_fetcher.py`. |
| Tradutor (LibreTranslate em venv + argospm) | Fora do escopo. Sugerir descartar (pesado); a página pode sumir. |
| Calendário (Evolution Data Server) | Opcional (Fase 7): `services.gnome.evolution-data-server.enable`. |

**Lista de sistema** (o usuário aplica no `configuration.nix`; mantenha atualizada em `docs/ESTADO.md`):
- `security.polkit.enable`
- `services.upower.enable`
- `services.power-profiles-daemon.enable`
- `hardware.bluetooth.enable`
- `networking.networkmanager.enable`
- `services.udisks2.enable`
- `programs.gpu-screen-recorder.enable`
- `hardware.i2c.enable`
- e o que mais surgir.

---

## Fase 0 — Reconhecimento (não muda nada no sistema)

1. Detectar e registrar em `docs/ESTADO.md`:
   - `hyprctl version`, `quickshell --version` (se houver)
   - `nix-channel --list` e `sudo -n nix-channel --list 2>/dev/null` (se pedir senha, pergunte)
   - se o home-manager é standalone (`command -v home-manager`) ou módulo
   - onde estão o `home.nix` e o `rice.nix` atuais
   - `hyprctl monitors` e o layout de teclado
2. Clonar o upstream: `git clone https://github.com/bnsplits/dotfiles upstream && git -C upstream checkout 5b401d3eb3b50014e53a20cae03a6541e5f135c9`.
3. Gerar `docs/deps.md`: cada pacote de `upstream/setup` (`pacman_pkgs` e `aur_pkgs`), com uma destas marcações: atributo nixpkgs confirmado, substituto, sistema ou descartar.
4. Ler `upstream/files/home/.config/quickshell/shell.qml`, `Paths.qml` e `Theme.qml` e resumir a arquitetura em 10 linhas no `ESTADO.md`.
5. **Pergunta obrigatória:** se o Hyprland for < 0.57 ou faltar recurso, propor canal unstable só pra `hyprland`/`quickshell`. Também confirmar teclado, monitor e quais opcionais (Fase 7) o usuário quer.

**Aceite:** `ESTADO.md` e `deps.md` prontos; nada instalado nem alterado no sistema.

## Fase 1 — Base Nix

1. `nix/pkgs/bnclip.nix`, com `cargoHash` correto. Confirmar que o `pkgs.matugen` do canal é 4.2.0 ou maior; se não for, **perguntar** (override de versão ou canal unstable só pra ele).
2. `nix/rice.nix` novo:
   - pacotes da Fase 0, quickshell com override, `python3.withPackages`, fontes, ícones e cursor;
   - `mkOutOfStoreSymlink` pra `quickshell/`, `hypr/hyprland/`, `matugen/` (em `~/.config/matugen`), `scripts/` e `assets/themes/bn-adw`;
   - remover Waybar, fuzzel, mako, hyprpaper e hyprlock do rice antigo; manter kitty (com `include colors.conf`) e hypridle (Fase 6).
3. Estrutura de pastas e `.gitignore` (ver `CLAUDE.md`). Copiar `LICENSE` (GPL-3.0) do upstream.

**Aceite:** `nix-instantiate --parse` limpo; `home-manager build` (ou `nixos-rebuild build`) ok; `bnclip --help` e `matugen --version` (≥ 4.2.0) rodam a partir do `result/home-path/bin/`. Peça pro usuário aplicar.

## Fase 2 — Hyprland

1. Portar `upstream/.../hypr/hyprland/lua/` pra `hypr/hyprland/lua/`. No HM, `extraConfig` vira só a sequência de `require(...)` do `hyprland.lua` original, mantendo `configType = "lua"`. O diretório `json/` precisa ser gravável.
2. Ajustar:
   - `autostart.lua` conforme o mapa;
   - `env.lua` (`BN_SCRIPTS`);
   - `monitors.lua` (monitor real da Fase 0);
   - `input.lua` (teclado confirmado);
   - `keybindings.lua` (kitty; nautilus só se instalado).
3. As bordas do Hyprland no upstream são branco translúcido fixo (`general.lua`), sem template de cor. Não há nada a adaptar aqui.
4. Ligar `misc.allow_session_lock_restore = true` (rede de segurança pra Fase 6).

**Aceite:** `Hyprland --verify-config` sem erro; depois do `hyprctl reload`, os atalhos de `upstream/README.md` funcionam (exceto os das superfícies ainda não portadas).

## Fase 3 — Cores, wallpaper e barra

1. Ligar o `matugen/` do repo em `~/.config/matugen` e aplicar as 3 mudanças de `docs/MATUGEN.md` (select-wallpaper, `Paths.qml`, `AccentDots.qml`).
2. Portar `scripts/select-wallpaper` e `wallwatch` com awww/swww. Wallpaper padrão em `assets/`.
3. Copiar `quickshell/` inteiro do upstream e, **no `shell.qml`, comentar as superfícies não portadas**, deixando só a barra. Aplicar o mapa (shebangs, jq, pacman).
4. Testar:
   - parar a Waybar antiga e o mako só durante o teste (`systemctl --user stop waybar`);
   - rodar `qs -p ~/rice/quickshell`;
   - comparar com `referencia/00-barra-zoom-2x.jpg`, `01-…` e as screenshots do upstream.

**Aceite:** barra igual à referência:
- pílulas de workspaces 1–9 (ativo com destaque na cor de acento);
- recursos (CPU %, temperatura, RAM);
- mídia;
- data/hora com segundos;
- clima;
- ícones do centro de controle;
- módulo de bateria **escondido** (é desktop).

Trocar o wallpaper retinge a barra (refs 14 e 15). Log do `qs` sem erros.

## Fase 4 — Launcher

Páginas: apps, arquivos, clipboard (bnclip), emojis, calculadora (qalc), atalhos, monitores, processos, wallpapers locais, comandos e busca web.

**Aceite:** refs 05, 06, 07, 09, 10 e 16; todos os atalhos `SUPER+…` do launcher abrem a página certa.

## Fase 4b — Seletor de wallpaper em paralelogramo

Seguir `docs/SELETOR-WALLPAPER.md`. Os componentes já estão prontos e testados em `componentes/seletor-wallpaper/`; aqui é só integrar: janela overlay, filtro por cor no `WallpaperService`, grupo de cor no `wallwatch`, SUPER+W e aplicar via `select-wallpaper` + matugen.

**Aceite:** o que está na seção "Aceite" de `docs/SELETOR-WALLPAPER.md`.

## Fase 5 — Painéis e serviços

- Centro de controle (relógio/cronômetro, rede, Bluetooth, áudio, tela, notificações, bandeja, inibidor, color picker)
- Notificações + toast
- OSD de volume/brilho
- Popup de mídia (MPRIS) e de recursos
- Alt-tab com prévias
- Relógio no desktop
- Agente polkit
- Seletor de compartilhamento de tela
- Captura e gravação

Página Updates: conforme a decisão da Fase 0.

**Aceite:** refs 01, 02, 03, 04, 08, 11 e 13; uma notificação de teste (`notify-send oi`) aparece no estilo certo; `pkexec true` abre o diálogo polkit do shell.

## Fase 6 — Bloqueio e inatividade

1. Antes de testar, deixar um TTY de emergência aberto (Ctrl+Alt+F3) e confirmar `allow_session_lock_restore`.
2. `LockService` usa `PamContext` com a config padrão (`login`). Se falhar, propor `security.pam.services.<nome>` pro usuário aplicar.
3. hypridle via HM com os comandos do `upstream/.../hypr/hypridle.conf` (`qs ipc call lock …`). Conferir a sintaxe do `hl.dsp.dpms` na versão instalada (`on`/`off` ou `enable`/`disable`).

**Aceite:** ref 12; desbloqueia com a senha certa e recusa a errada; tela desliga e volta no timeout.

## Fase 7 — Opcionais (só os que o usuário escolher)

- **Wallhaven/Unsplash:** chave em arquivo, nunca em argv.
- **Greeter greetd:** `services.greetd` no NixOS, ACL do upstream adaptada.
- **Calendário** via EDS.
- **cava** com tema.
- **Todoist.**
- **Tradutor:** sugerir não fazer.

## Fase 8 — Polimento

- Modo powersaver testado com um jogo aberto.
- CPU do `qs` em repouso abaixo de 2%.
- README do repo com prints, créditos ao bnsplits e GPL-3.0.
- Remover o que sobrou do rice antigo.

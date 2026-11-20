# Dependências — upstream (Arch) → NixOS

Verificado com `nix-instantiate --eval` contra o canal do sistema
**nixpkgs 26.05.14234.f1e5c356f35d** em 2026-11-20.

Legenda: **nixpkgs** = atributo confirmado · **substituto** = outro pacote faz o papel ·
**sistema** = vai no `configuration.nix` · **descartar** = não entra no port.

## `pacman_pkgs`

| Upstream | Destino | Atributo / versão | Nota |
|---|---|---|---|
| hyprland | sistema | `hyprland` 0.55.4 | já ligado via `programs.hyprland` |
| hypridle | nixpkgs | `hypridle` 0.1.7 | Fase 6 |
| hyprlock | descartar | — | a tela de bloqueio é a do Quickshell (`LockService`) |
| hyprsunset | nixpkgs | `hyprsunset` 0.3.3 | |
| hyprpicker | nixpkgs | `hyprpicker` 0.4.7 | color picker do centro de controle |
| hyprshutdown | nixpkgs | `hyprshutdown` 0.1.1 | |
| uwsm | nixpkgs | `uwsm` 0.26.4 | só se o greeter entrar (Fase 7) |
| qt6-5compat | nixpkgs | `qt6.qt5compat` 6.11.2 | **obrigatório**: `SymbolicIcon.qml` usa `Qt5Compat.GraphicalEffects`, e o `quickshell` do nixpkgs não traz |
| awww | nixpkgs | `awww` 0.12.1 | o atributo `swww` foi renomeado para `awww`; binários `awww` e `awww-daemon` existem, os comandos do upstream valem |
| plasma-workspace | substituto | `kdePackages.plasma-integration` | só serve ao `QT_QPA_PLATFORMTHEME=kde` do `env.lua`; alternativa mais leve: `qt6Packages.qt6ct` + `QT_QPA_PLATFORMTHEME=qt6ct`. **Decisão pendente (P6).** |
| kitty | nixpkgs | já instalado (`hyprland.nix`) | passa a incluir `colors.conf` |
| ghostty, wezterm | descartar | — | o usuário usa kitty; sai do `config.toml` do bnchroma |
| cava | nixpkgs | `cava` 0.10.7 | opcional (Fase 7) |
| tmux | descartar | — | autostart do upstream exporta env pro tmux; sai |
| fzf | nixpkgs | `fzf` 0.72.0 | |
| jq | nixpkgs | `jq` 1.8.2 | **falta hoje**; `mpris_players_processor.sh` chama `/usr/bin/jq` |
| curl | nixpkgs | `curl` 8.23.0 | já presente |
| wl-clipboard | nixpkgs | `wl-clipboard` 2.3.0 | já presente |
| grim | nixpkgs | `grim` 1.5.0 | captura |
| slurp | nixpkgs | `slurp` 1.5.0 | captura |
| wtype | nixpkgs | `wtype` 0.4 | emojis / colar do launcher |
| tesseract + data-eng | nixpkgs | `tesseract` 5.5.4 | OCR da captura; o pacote já traz `eng`. `tesseractLanguages` não existe — para mais idiomas usar `tesseract5.override { enableLanguages = [...]; }` |
| imagemagick | nixpkgs | `imagemagick` 7.1.2-34 | |
| ffmpeg | nixpkgs | `ffmpeg` 8.1.3 | |
| file | nixpkgs | `file` 5.47 | |
| libjxl | nixpkgs | `libjxl` 0.11.2 | |
| brightnessctl | nixpkgs | `brightnessctl` 0.5.1 | sem uso real num desktop sem painel interno |
| ddcutil | sistema | `ddcutil` 2.2.7 | precisa de `hardware.i2c.enable` + grupo `i2c` |
| udiskie | nixpkgs | `udiskie` 2.6.2 | precisa de `services.udisks2.enable` |
| inotify-tools | nixpkgs | `inotify-tools` 4.25.9.0 | `hyprctl reload` ao mudar os JSONs |
| rsync | descartar | — | só o `setup` do Arch usava |
| gtk3 / gtk4 | nixpkgs | 3.24.52 / 4.22.5 | vêm por dependência; o tema `bn-adw` é GTK3+GTK4 |
| gtk-update-icon-cache | substituto | binário dentro de `gtk3` | não existe como atributo próprio |
| glib2 | nixpkgs | `glib` 2.88.3 | `gsettings` |
| dconf | nixpkgs | `dconf` 0.49.0 | |
| libnotify | nixpkgs | `libnotify` 0.8.8 | **falta hoje**; `notify-send` |
| xdg-utils | nixpkgs | `xdg-utils` 1.2.1 | |
| xdg-desktop-portal(+gtk, +hyprland) | sistema | já ligados no `hyprland.nix` | o autostart do upstream que chama `/usr/lib/xdg-desktop-portal` sai |
| networkmanager | sistema | já ligado | |
| bluez | sistema | `hardware.bluetooth.enable` | hoje só o pacote `bluez` está em `pacotes.txt`, o serviço **não** está ligado |
| upower | sistema | `services.upower.enable` | 6 QMLs importam `Quickshell.Services.UPower` |
| power-profiles-daemon | sistema | `services.power-profiles-daemon.enable` | base do modo powersaver |
| pipewire / wireplumber / -pulse / -alsa | sistema | verificar se já estão ligados | `wpctl` vem do `wireplumber` |
| pacman-contrib | descartar | — | `checkupdates`; a página Updates some ou vira info do Nix (**P4**) |
| polkit | sistema | já ligado | o agente passa a ser o do Quickshell; `hyprpolkitagent` pode sair |
| procps-ng | nixpkgs | `procps` 4.0.6 | |
| psmisc | nixpkgs | `psmisc` 23.7 | |
| iputils | nixpkgs | `iputils` 20250605 | ping do módulo de rede |
| util-linux | nixpkgs | `util-linux` 2.42.4 | |
| zoxide | nixpkgs | `zoxide` 0.9.9 | opcional |
| fd | nixpkgs | `fd` 10.4.2 | busca de arquivos do launcher |
| vim | descartar | — | o usuário usa neovim |
| zenity | nixpkgs | `zenity` 4.2.2 | diálogos de arquivo de alguns scripts |
| libqalculate | nixpkgs | `libqalculate` 5.10.0 | binário `qalc`, página calculadora |
| gpu-screen-recorder | sistema | `programs.gpu-screen-recorder.enable` | o wrapper com capabilities só existe no módulo |
| fontconfig | nixpkgs | `fontconfig` 2.17.1 | |
| adwaita-icon-theme | nixpkgs | `adwaita-icon-theme` 50.0 | base do `recolor-adwaita` |
| papirus-icon-theme | nixpkgs | `papirus-icon-theme` 20250501 | `//@ pragma IconTheme Papirus-Dark` |
| noto-fonts | nixpkgs | `noto-fonts` 2026.05.01 | |
| noto-fonts-emoji | nixpkgs | `noto-fonts-color-emoji` 2.051 | `Theme.fontFamilies.emoji` |
| ttf-roboto | nixpkgs | `roboto` 3.015 | `Theme.fontFamilies.text` |
| ttf-jetbrains-mono-nerd | nixpkgs | `nerd-fonts.jetbrains-mono` 3.4.0 | já instalado |
| gnome-control-center | descartar | — | atalho do centro de controle; opcional |
| gnome-calendar / gnome-clocks | descartar | — | opcional |
| nautilus | nixpkgs | `nautilus` 50.4 | já instalado |
| evolution-data-server | sistema | `services.gnome.evolution-data-server.enable` | só se o calendário entrar (Fase 7, **P5**) |
| gnome-settings-daemon | descartar | — | era só pelo `gsd-rfkill` |
| geoclue | sistema | `services.geoclue2.enable` | alternativa ao clima por HTTP sem TLS (**P3**) |
| greetd | sistema | `services.greetd` | só na Fase 7 (**P5**); hoje o DM é o GDM |
| acl | nixpkgs | `acl` 2.4.0 | só com greeter |
| base-devel / git | — | já presentes | |

## `aur_pkgs`

| Upstream | Destino | Atributo / versão |
|---|---|---|
| quickshell-git | nixpkgs + override | `quickshell` **0.3.0** (não 0.3.2) — ver ESTADO.md |
| ttf-material-symbols-variable-git | nixpkgs | `material-symbols` — traz `MaterialSymbolsSharp[...].ttf`, que é a família usada |
| morewaita-icon-theme | nixpkgs | `morewaita-icon-theme` 49 |
| bibata-cursor-theme-bin | nixpkgs | `bibata-cursors` 2.0.7 (`Bibata-Modern-Ice`) |
| upscayl-ncnn | nixpkgs | `upscayl` 2.15.0 — já instalado. O `upscale-wallpaper` aponta pra `/usr/lib/upscayl/models`, precisa de ajuste |

## Python

`python3.withPackages` — hoje **não há python3 no sistema**.

| Upstream | nixpkgs | Nota |
|---|---|---|
| python | `python3` 3.13.17 | |
| python-requests | `python3Packages.requests` 2.33.1 | |
| python-watchdog | `python3Packages.watchdog` 6.0.0 | |
| python-pillow | `python3Packages.pillow` 13.0.0 | |
| python-pillow-jpegxl-plugin | **FALTA** → `python3Packages.jxlpy` 0.9.5 | API diferente; testar ou dropar o suporte a JXL em wallpaper |
| python-dbus | `python3Packages.dbus-python` 1.4.0 | |
| python-gobject | `python3Packages.pygobject3` 3.56.3 | |
| python-opencv | `python3Packages.opencv4` 4.13.0 | pesado (~1 GB); só o `rect_detector.py` usa |
| python-psutil | `python3Packages.psutil` 7.2.2 | |

## Fontes que não existem no nixpkgs (vão para `assets/fonts/`, copiadas do upstream)

| Família | Origem no upstream |
|---|---|
| Google Sans Flex (`Theme.fontFamilies.main`) | `files/home/.fonts/GoogleSansFlex` |
| Open Runde (`.runde`) | `files/home/.fonts/OpenRunde` |
| Outfit (`.outfit`) | `files/root/usr/share/fonts/Outfit` |

Google Sans, Rubik, Bebas Neue e 3270 estão no upstream mas **não são referenciadas** pelo `Theme.qml` — não copiar.

## Binários Rust (compilar do fonte, Fase 1)

| Programa | Repo | Commit |
|---|---|---|
| bnchroma | github.com/bnsplits/bnchroma | `6e7fb7bb6b2b1686ac0fafbeb59c0861b0a1083a` |
| bnclip | github.com/bnsplits/bnclip | `adef78ab2bfdf863150840474d5edb076d4bedc4` |

## Scripts do upstream descartados

`bnpkgi`, `bnpkgr` (pacman), `tmux-main`, `upscale-wallpaper` (só se o usuário quiser; precisa reapontar os modelos do upscayl), `todoist` (Fase 7, **P5**), `libretranslate` (fora do escopo).

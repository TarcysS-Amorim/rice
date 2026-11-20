# Estado do port

> Mantido por mim (Claude Code). Atualizado ao fim de cada fase.

**Fase atual:** 0 (reconhecimento) — concluída em 2026-11-20. Nada instalado nem alterado.

---

## 1. Ambiente detectado

| Item | Valor |
|---|---|
| NixOS | `26.05.14234.f1e5c356f35d` (Yarara) — canal **nixos** do root, **sem flakes** no config |
| `NIX_PATH` | `nixpkgs=/nix/var/nix/profiles/per-user/root/channels/nixos` (resolve como usuário, sem sudo) |
| Rebuild | alias `rebuild` = `nh os switch -f '<nixpkgs/nixos>'` (`programs.nh` ligado) |
| Hyprland | **0.55.4** (nixpkgs tem exatamente 0.55.4 — canal em dia) |
| Config do Hyprland | **Lua nativo**: `~/.config/hypr/hyprland.lua`, API `hl.*`. Escrito à mão, não gerado |
| Quickshell | **não instalado**. nixpkgs tem **0.3.0** |
| Shell do usuário | fish |
| Teclado | `br` (ABNT2) — confirmado via `hyprctl devices`, keymap "Portuguese (Brazil)" |
| GPU | AMD iGPU (amdgpu, card1) |
| Display manager | **GDM** |
| Portais | `xdg-desktop-portal` + `-gtk` + `-hyprland`, já ligados |

### Monitores — **são dois**

| Saída | Modelo | Modo | Posição | Transform | Foco |
|---|---|---|---|---|---|
| `DP-1` | AOC 24G4 | 1920x1080@120.003 | `0x0` | **1 (90°, retrato)** | não |
| `HDMI-A-1` | Samsung S34CG50 | **3440x1440@100** (ultrawide) | `1080x0` | 0 | sim |

O `CLAUDE.md` falava em monitor no singular. A barra do upstream desenha em **um** monitor só
(`Bar.qml`: `screen: Quickshell.screens.find(s => s.name === GlobalSettings.mainMonitor)`),
então é preciso escolher qual. Ver **P2**.

### Serviços de sistema — situação atual

Já ligados em `/etc/nixos/`: `security.polkit`, `hardware.bluetooth` (+`powerOnBoot`),
`networking.networkmanager`, `services.pipewire` (+alsa/pulse/32bit), `security.rtkit`,
`programs.hyprland`, `xdg.portal`, `services.gnome.gnome-keyring`, `programs.steam`,
`programs.gamescope`, `programs.gamemode`, `services.flatpak`, `virtualisation.libvirtd`.

**Faltam ligar** (lista que o usuário aplica no `configuration.nix` — Fase 1):

```nix
services.upower.enable = true;                  # Quickshell.Services.UPower (6 QMLs)
services.power-profiles-daemon.enable = true;   # base do modo powersaver
services.udisks2.enable = true;                 # udiskie / montagem de mídia
programs.gpu-screen-recorder.enable = true;     # gravação de tela (o wrapper só existe no módulo)
hardware.i2c.enable = true;                     # ddcutil (brilho de monitor externo)
users.users.fall.extraGroups = [ ... "i2c" ];
# services.geoclue2.enable = true;              # só se a decisão do clima for geoclue (P3)
```

---

## 2. Descoberta que muda o plano: **não existe home-manager**

O `CLAUDE.md` parte de "home-manager sem flakes" e de um `rice.nix` com Waybar, fuzzel, mako,
hyprpaper, hyprlock, hypridle, kitty, Bibata e adw-gtk3. **Nada disso existe nesta máquina.**

Verificado:

- `command -v home-manager` → não existe; não há `/nix/var/nix/profiles/per-user/fall/`.
- `grep -rl home-manager /etc/nixos/` → zero ocorrências.
- `/etc/nixos/` tem só `configuration.nix`, `hardware-configuration.nix` e `hyprland.nix`.
- O `hyprland.nix` é uma sessão Hyprland **crua** e assumida como tal: compositor + kitty +
  `hyprpolkitagent` + `wl-clipboard`, "sem barra, sem launcher e sem daemon de notificação".
- Os pacotes do usuário estão em `environment.systemPackages` (`/etc/nixos/pacotes.txt`).
- `~/.config/hypr/hyprland.lua` é um arquivo do usuário, com três backups ao lado.

**Consequência:** não há rice antigo pra remover (nada de Waybar/fuzzel/mako/hyprpaper), e a
Fase 1 não pode entregar um módulo home-manager sem antes instalar o home-manager. Ver **P1**.

Ponto bom: o upstream também usa **Lua nativo** do Hyprland
(`hyprland.lua` + `hyprland/lua/*`), exatamente o mesmo mecanismo que já está em uso aqui.
Não há `configType = "lua"` de home-manager envolvido — o Hyprland lê o `.lua` sozinho.

### Coisas que faltam no sistema e o port precisa

`python3` (nenhum!), `jq`, `grim`, `slurp`, `inotify-tools`, `libnotify`/`notify-send`,
`awww`, `cargo`/`rustc` (só pra build), `quickshell`.

---

## 3. Quickshell 0.3.0 — o que mudou em relação ao suposto

O `CLAUDE.md` dizia 0.3.2; o canal tem **0.3.0** (`pkgs/by-name/qu/quickshell`,
tag `v0.3.0` do git.outfoxxed.me). Baixei o fonte e conferi os módulos:

```
src/: bluetooth  network  widgets  wayland/{hyprland,session_lock,screencopy,wlr_layershell,...}
src/services/: greetd  mpris  notifications  pam  pipewire  polkit  status_notifier  upower
```

Todos os 14 imports `Quickshell.*` do upstream têm módulo correspondente:
`Quickshell`, `.Io`, `.Wayland`, `.Hyprland`, `.Widgets`, `.Networking`, `.Bluetooth`,
`.Services.{UPower,Notifications,Mpris,SystemTray,Polkit,Pipewire,Pam,Greetd}`.

**Override obrigatório:** o derivation não tem `qt6.qt5compat` em `buildInputs`, e
`components/SymbolicIcon.qml` importa `Qt5Compat.GraphicalEffects`. Sem isso o shell nem carrega.

Risco em aberto: o upstream usa `quickshell-git`, então pode chamar API posterior à 0.3.0.
Isso só aparece no log do `qs` (Fase 3). Se aparecer, a saída é corrigir o QML ou propor um
`quickshell` compilado de um commit mais novo.

---

## 4. Arquitetura do shell upstream (10 linhas)

149 arquivos QML, 27.309 linhas, mais 9 arquivos `.js` em `lib/`.

1. `shell.qml` é a raiz: pragmas (`UseQApplication`, `QSG_RHI_BACKEND=vulkan`, `IconTheme Papirus-Dark`)
   e um `ShellRoot` que instancia tudo.
2. No `Component.onCompleted` ele toca os singletons `Global*` (Ipc, Shortcuts, Cache, States,
   Settings, Data) e depois ~30 `*Service` de `services/`, forçando a criação de cada um.
3. Cada superfície é um `LazyLoader` com `active: GlobalSettings.loadX` — dá pra desligar bar,
   launcher, osd, notifications, polkit, dialog, capture, alttab, lock e desktop um por um.
   É esse o gancho pra portar peça por peça.
4. `GlobalIpc` recebe por `Binding` as instâncias de launcher/dialog/popup/capture/screensharepicker,
   e é o alvo de `qs ipc call ...` vindo dos atalhos do Hyprland.
5. `Paths.qml` (singleton) centraliza caminhos: `Quickshell.shellDir` para `store/`, `scripts/`
   e `assets/`; `~/.local/state/bnsplit` para estado; `~/.cache/bnsplit` para cache;
   `~/.config/hypr/hyprland/json/*.json` para falar com o Hyprland.
6. O `Component.onCompleted` do `Paths` faz `touch`/`mkdir -p` nesses caminhos — logo
   `store/`, dentro do repo, **precisa ser gravável** (daí o `mkOutOfStoreSymlink`).
7. `Theme.qml` (singleton) lê `store/colors.json` com um `FileView` `watchChanges: true`:
   o bnchroma reescreve o arquivo e o shell se retinge sozinho, sem reload.
8. O `Theme` expõe `colors` (16 cores + papéis: bgBase/bgSurface/…, texto, success/info/warning/error),
   `fontFamilies` e `fontPixelSizes`; `lib/ColorUtils.js` faz transparência e mistura.
9. A comunicação com o Hyprland é de mão dupla: o shell **escreve** `hyprland/json/*.json`
   (monitores, regras, decoração, powersaver) e um `inotifywait` no autostart dispara `hyprctl reload`;
   o shell **lê** eventos pelo módulo `Quickshell.Hyprland`.
10. A barra é **um único monitor** (`GlobalSettings.mainMonitor`), em duas `PanelWindow`
    sobrepostas: uma só pra reservar a zona exclusiva, outra em tela cheia com máscara de entrada
    por módulo — é assim que os pop-ups da barra funcionam sem roubar o clique.

---

---

## 5. Decisões tomadas

| # | Decisão | Motivo |
|---|---|---|
| D1 | `awww` (ex-`swww`) e não `hyprpaper` | o atributo `swww` foi renomeado pra `awww` no nixpkgs; é o mesmo programa que o upstream usa, os comandos batem |
| D2 | Tela de bloqueio = `LockService` do Quickshell; `hyprlock` descartado | é o que a referência 12 mostra |
| D3 | Fontes Google Sans Flex, Open Runde e Outfit copiadas do upstream pra `assets/fonts` | não existem no nixpkgs |
| D4 | Google Sans, Rubik, Bebas Neue e 3270 **não** entram | o `Theme.qml` não as referencia |
| D5 | `material-symbols` do nixpkgs serve | traz `MaterialSymbolsSharp`, a família pedida |
| D6 | `python3Packages.opencv4` entra, mas isolado | ~1 GB só pro `rect_detector.py`; se incomodar, vira opcional |
| **D7** | **Sem home-manager.** Pacotes em `environment.systemPackages`, via um `nix/rice-sistema.nix` importado pelo `configuration.nix`. Os diretórios vão pro `~/.config` por symlink comum apontando pro repo (no lugar do `mkOutOfStoreSymlink`, que é opção de HM). Fontes do nixpkgs via `fonts.packages`; as três do upstream em `~/.local/share/fonts` por symlink. | resposta do usuário (P1): não instalar camada nova; o Hyprland já lê Lua nativo sem HM |
| **D8** | **Monitor principal da barra: `HDMI-A-1`** (Samsung ultrawide 3440x1440). `GlobalSettings.mainMonitor` fica configurável do mesmo jeito. | resposta do usuário (P2) |
| **D9** | **Clima por coordenadas fixas** num arquivo de config local. Sai o `ip-api.com` por HTTP sem TLS e sai o `launch-geoclue`; `services.geoclue2` **não** entra. | resposta do usuário (P3) |
| **D10** | **`QT_QPA_PLATFORMTHEME=qt6ct`** com `qt6Packages.qt6ct`. Sai o `kde` e o `kdePackages.plasma-integration`. | resposta do usuário (P4/P6) |

### Consequências do D7 na estrutura do repo

O `CLAUDE.md` descreve `nix/rice.nix` como módulo home-manager. Com o D7 vira:

```
nix/rice-sistema.nix   módulo NixOS, importado pelo /etc/nixos/configuration.nix
nix/pkgs/              bnchroma.nix, bnclip.nix (iguais ao previsto)
scripts/link-config    cria os symlinks ~/.config/{quickshell,hypr/hyprland,bnchroma} e
                       ~/.local/share/bnsplit/scripts -> ~/rice/..., rodado uma vez pelo usuário
```

Validação da Fase 1 passa a ser `nixos-rebuild build -I nixos-config=...` em vez de `home-manager build`.
O `~/.config/hypr/hyprland.lua` atual (e os 3 backups) ficam preservados — eu renomeio pra
`hyprland.lua.pre-rice` antes de pôr o do port.

## 6. Pendências e perguntas

Respondidas na Fase 0: P1 → D7 · P2 → D8 · P3 → D9 · P6 → D10.

Em aberto, decidir mais pra frente:

- **P4 — página Updates.** Era pacman/`checkupdates`. **Proposta: remover.** Alternativa: página
  só-leitura com geração atual e data do canal do Nix. Decidir na Fase 5.
- **P5 — opcionais da Fase 7.** Quais entram: greeter greetd (hoje é GDM), calendário via
  Evolution Data Server, cava, Todoist, Wallhaven/Unsplash. Decidir na Fase 7.
- **P7 — Hyprland 0.55.4.** O `PLANO.md` manda propor canal unstable se for < 0.57, mas o canal
  já está em dia (nixpkgs = 0.55.4) e o Quickshell 0.3.0 tem todos os módulos. **Proposta:
  ficar no 0.55.4** e só reavaliar se o `--verify-config` reclamar de alguma chave do Lua do
  upstream (que é escrito pra hyprland-git). Decidir na Fase 2, com o log na mão.

---

## 7. Log de fases

### Fase 0 — reconhecimento (2026-11-20) ✅
- Ambiente detectado (seções 1–3); nada instalado, nada alterado no sistema.
- `upstream/` clonado em `5b401d3eb3b50014e53a20cae03a6541e5f135c9` (204 MB, fora do git deste repo).
- `docs/deps.md` escrito: todo pacote do `setup` classificado contra o canal 26.05.
- Arquitetura do shell resumida (seção 4).
- Perguntas P1, P2, P3 e P6 respondidas pelo usuário → decisões D7–D10.

# Estado do port

> Mantido por mim (Claude Code). Atualizado ao fim de cada fase.

**Fase atual:** 5 (painéis e serviços) — a começar.
Fases 0–4b concluídas e aplicadas; correções e detalhes D7–D12 em cima delas.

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
| **D13** | **Fica o bnchroma; o matugen foi descartado.** A avaliação (doc, `config.toml`, `vars.json` e 5 templates) está arquivada em `arquivo/`. | resposta do usuário ao kit de 2026-11-21: o bnchroma já está empacotado e funcionando desde a Fase 3, é idêntico ao upstream e oferece 8 cores candidatas em vez de 4. Além disso o `pkgs.matugen` do canal é **4.0.0**, sem a flag `--show-source-colors` que as bolinhas de destaque precisam — exigiria override de versão no repo. |
| **D14** | **Visualizer de cava na ilha de mídia.** O `cava` roda em modo raw/ascii por `Process`, com config próprio gerado pelo Nix (`cavaConfigIlha` no `rice-sistema.nix`, vai pro `/nix/store`) e passado por `-p`. Caminho e número de barras chegam ao QML por `BN_CAVA_CONFIG`/`BN_CAVA_BARS`. O `~/.config/cava` do usuário fica intocado. | pedido do usuário; o config no store deixa barras/framerate numa fonte só, que é de onde a largura da ilha é calculada |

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

Aberta na Fase 4b: **P8** (o Quickshell não recarrega sozinho) — detalhada no log da fase.

Em aberto, decidir mais pra frente:

- **P4 — página Updates.** Era pacman/`checkupdates`. **Proposta: remover.** Alternativa: página
  só-leitura com geração atual e data do canal do Nix. Decidir na Fase 5.
- **P5 — opcionais da Fase 7.** Quais entram: greeter greetd (hoje é GDM), calendário via
  Evolution Data Server, cava, Todoist, Wallhaven/Unsplash. Decidir na Fase 7.
- ~~**P7 — Hyprland 0.55.4.**~~ **Resolvida na Fase 2: fica no 0.55.4.** (texto original) O `PLANO.md` manda propor canal unstable se for < 0.57, mas o canal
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

### Fase 1 — base Nix (2026-11-20) ✅

Nada aplicado no sistema: só `nix-build` e `nixos-rebuild build`.

**Entregue**

- `nix/pkgs/bnchroma.nix` (0.2.1) e `nix/pkgs/bnclip.nix` (0.2.1), `buildRustPackage` com
  `fetchFromGitHub` nos commits fixos. Ambos são Rust puro — o `image` do bnchroma entra com
  `default-features = false`, então não há dependência de biblioteca C.
  Hashes conferidos: src e `cargoHash` reais, nada de `fakeHash` sobrando.
- `nix/rice-sistema.nix`: módulo NixOS com pacotes, fontes, serviços e variáveis de sessão.
- `scripts/link-config`: cria os symlinks do `$HOME` pro repo (papel do `mkOutOfStoreSymlink`).
  Idempotente; o que já existe e não é nosso vira `*.pre-rice`.
- `assets/fonts/`: Google Sans Flex, Open Runde e Outfit copiadas do upstream (5,2 MB).
  Só as **variáveis** — as estáticas do upstream registram "Google Sans Flex 24pt" e o
  `Theme.qml` pede "Google Sans Flex".
- `README.md` com crédito ao bnsplits, `LICENSE` (GPL-3.0) e `.gitignore`.

**Validação**

| Checagem | Resultado |
|---|---|
| `nix-instantiate --parse` nos 3 `.nix` | limpo |
| `nix-build` bnchroma / bnclip | ok; `--help` dos dois roda |
| `nixos-rebuild build` com o módulo importado | ok (`nixos-system-nixos-26.05.14234`) |
| `quickshell --version` do build | `0.3.0 (revision tag-v0.3.0, distributed by Nixpkgs)` |
| **`import Qt5Compat.GraphicalEffects`** | **carrega** — testado de verdade com um `shell.qml` mínimo; o override põe o `qt5compat` no `NIXPKGS_QT6_QML_IMPORT_PATH` do wrapper |
| Famílias de fonte via `fc-query` | as 7 que o `Theme.qml` pede: Google Sans Flex, Roboto, Outfit, Open Runde, JetBrainsMono NF, Noto Color Emoji, Material Symbols Sharp |
| Binários no `system-path` | bnchroma, bnclip, quickshell, qs, awww, qalc, jq, grim, wtype, hyprpicker, hyprsunset, ddcutil, udiskie, notify-send |

A validação usou um `configuration.nix` descartável no scratchpad que importa
`/etc/nixos/configuration.nix` + `nix/rice-sistema.nix`, pra não tocar em `/etc/nixos`.

**O que o módulo liga de novo no sistema**

`services.upower`, `services.power-profiles-daemon`, `services.udisks2`,
`programs.gpu-screen-recorder`, `hardware.i2c` e o `fall` no grupo `i2c`.
Conferido por eval: o `i2c` entra junto com `networkmanager wheel libvirtd`, não substitui.

**Variáveis de sessão definidas:** `BN_SCRIPTS=/home/fall/rice/scripts`,
`QT_QPA_PLATFORMTHEME=qt6ct`, `XCURSOR_THEME=Bibata-Modern-Ice`, `XCURSOR_SIZE=24`.
O `GTK_THEME=bn-adw` do upstream **ainda não** entra — o tema só existe na Fase 3, e defini-lo
antes quebraria os apps GTK.

**Pendências que a Fase 1 deixa para as seguintes**

- `python3Packages.opencv4` (~1 GB) entra pro `rect_detector.py`. Se pesar, tirar da lista.
- Sem suporte a JXL no wallpaper: o `pillow-jxl-plugin` não existe no nixpkgs (ver `deps.md`).
- `hyprpolkitagent` continua no `hyprland.nix` do usuário. Sai na Fase 5, quando o agente
  polkit do Quickshell entrar.
- `kitty`: o `include colors.conf` entra no `~/.config/kitty/kitty.conf` na Fase 3, junto com
  o template do bnchroma.

### Fase 2 — Hyprland (2026-11-20) ✅

**Entregue**

- `hypr/hyprland.lua` + `hypr/hyprland/lua/` portados do upstream (26 arquivos, cópia fiel
  exceto onde marcado). Os `utils/` (dkjson, json, fuzzy, windows, workspaces) e as
  `rules/` (layerrules, windowrules, workspacerules) foram copiados sem tocar.
- `scripts/link-config` rodado: `~/.config/hypr/hyprland.lua` e `~/.config/hypr/hyprland`
  agora apontam pro repo. O que havia antes virou `hyprland.lua.pre-rice` e
  `hyprland.pre-rice` (os três `.bak-*` do usuário continuam onde estavam).

**Adaptações (cada uma comentada no arquivo)**

| Arquivo | O que mudou |
|---|---|
| `env.lua` | reescrito. Saíram os caminhos do Arch (`/usr/lib/qt6/bin`, `/usr/bin/vendor_perl`, `/opt/android-sdk`) e o PATH de desenvolvimento do autor (spicetify, pnpm, flutter, pub-cache, herd-lite). `BN_SCRIPTS` → `~/rice/scripts`. `QT_QPA_PLATFORMTHEME` → `qt6ct` (D10). `BROWSER` → `brave`. `XDG_MENU_PREFIX="arch-"` fora. `GTK_THEME=bn-adw` comentado até a Fase 3. Corrigido o `ELECTRO_OZONE_PLATFORM_HINT` do upstream para `ELECTRON_`. |
| `monitors.lua` | ganhou um padrão com os monitores reais (DP-1 em retrato a `0x0`, HDMI-A-1 a `1080x0`) para quando `monitors.json` ainda estiver vazio. Sem isso o Hyprland subiria em automático e a AOC perderia a rotação. |
| `config/input.lua` | teclado `br` (ABNT2). Mantidas as preferências que já eram desta máquina: `accel_profile="flat"`, `repeat_rate=40`, `repeat_delay=400`. Saíram `kb_variant="altgr-intl"`, `kb_options="caps:escape"` e `sensitivity`. |
| `config/misc.lua` | `allow_session_lock_restore = true` (rede de segurança da Fase 6). |
| `config/binds.lua` | `drag_center_window` comentado: **não existe no 0.55.4**, só no hyprland-git. |
| `autostart.lua` | reescrito. Fora: `/usr/lib/xdg-desktop-portal`, `/usr/lib/gsd-rfkill`, kdeconnect, geary, tmux, todoist, `launch-geoclue` (D9), `xdg-desktop-portal-wallpaper-hypr`. Dentro: `hyprpolkitagent` (não é do upstream — lá o polkit é do Quickshell, que chega na Fase 5). `qs-nothp`, `wallwatch` e o `gtk-theme bn-adw` ficam comentados até a Fase 3; `hypridle` até a Fase 6. |
| `keybindings.lua` | fora o `SUPER+SHIFT+RETURN` (era ghostty + tmux) e o `SUPER+SHIFT+T` (tradutor, fora do escopo). Novos: `SUPER+CONTROL+SHIFT+Q` = sair do Hyprland (o upstream não tem atalho de saída, usa o menu de energia do Quickshell) e `SUPER+ALT+M` = mangohud-toggle (nesta máquina era `SUPER+SHIFT+M`, que aqui é scratchpad). |

**Validação**

| Checagem | Resultado |
|---|---|
| `Hyprland --verify-config` | `config ok` — e confirmei que o verify **executa** os `require` (um erro de sintaxe plantado em `config/misc.lua` foi apontado com arquivo e linha) |
| `hyprctl reload` | `ok`, nenhum erro no `hyprctl rollinglog` |
| Monitores depois do reload | DP-1 `1920x1080@120` transform 1 em `0x0`; HDMI-A-1 `3440x1440@100` em `1080x0` — iguais a antes |
| Atalhos carregados | 112 binds, 103 com descrição |
| Atalhos adaptados | `mod=69 Q — Exit Hyprland`, `mod=72 M — Toggle MangoHud`, e `SUPER+SHIFT+T` ausente, como planejado |
| Valores aplicados | `gaps_in 4`, `gaps_out 8`, `border_size 1`, `rounding 18`, `blur on`, `shadow on`, `kb_layout br`, `accel_profile flat`, `repeat_rate 40`, `allow_session_lock_restore true` |
| Ciclo JSON → reload | escrever `decoration.json` com `blur.enabled=false` desligou o blur sozinho; restaurado em seguida. É o mecanismo de `SUPER+G`, `SUPER+X`, `SUPER+CONTROL+B` e do powersaver |
| `gaps_out` em formato de tabela | `{top,bottom,left,right}` do `general.json` é aceito pelo `hl.config` no 0.55.4 (testado: virou `45 45 45 45`) |

**P7 resolvida: fica no Hyprland 0.55.4.** Conferi uma a uma, contra
`/run/current-system/sw/share/hypr/stubs/hl.meta.lua`, todas as chaves de config e todas as
funções `hl.*` que o upstream usa (`get_config`, `gesture`, `window_rule`, `layer_rule`,
`workspace_rule`, `monitor`, `notification`, `dsp.*`…). **Só `binds.drag_center_window` não
existe** — está comentada. Não há motivo pra canal unstable.

**Sobre o `colors.conf`** (item 3 do plano): o `~/.config/hypr/colors.conf` que o bnchroma gera
em sintaxe hyprlang **não é lido por nada** na config Lua — as cores de borda do upstream são
fixas (`rgba(FFFFFF4F)`). O único consumidor era o `hyprlock.conf`, descartado pela D2. Então
o template `hypr` sai do `config.toml` do bnchroma na Fase 3.

**O que ainda não está no ar**

O bloco `hl.on("hyprland.start", ...)` só dispara no login, não no `hyprctl reload`. Deixei
rodando à mão só o laço `inotifywait → hyprctl reload`, que é o que faz `SUPER+G` e `SUPER+X`
funcionarem agora. `awww-daemon` e `udiskie` sobem no próximo login (não subi o `awww-daemon`
à mão porque sem wallpaper definido — Fase 3 — ele só pintaria o fundo de preto).

### Fase 3 — cores, wallpaper e barra (2026-11-20) ✅

**Entregue**

- `bnchroma/config.toml` + 5 templates (quickshell, kitty, gtk-solid, gtk-xray, main-color).
  Saíram ghostty, wezterm, obsidian, qt/Plasma e **hypr** (o `colors.conf` que ele gerava não
  é lido por ninguém — ver Fase 2). O cava volta se a Fase 7 incluir o cava.
- `assets/themes/bn-adw` (tema GTK3+GTK4) copiado do upstream. O bnchroma reescreve os
  `colors-*.css` dele a cada troca de wallpaper, então **`git status` fica sujo depois de
  trocar o papel de parede** — é esperado, não é bug.
- `scripts/`: `select-wallpaper`, `wallwatch`, `recolor-adwaita`, `qs-nothp`.
- `quickshell/` inteiro (149 QML, 27 mil linhas) com as adaptações abaixo.
- `scripts/link-config` agora também garante o `include colors.conf` no `~/.config/kitty/kitty.conf`
  e semeia o `store/settings.json` com `mainMonitor` na primeira execução.
- `autostart.lua` e `env.lua` com as linhas da Fase 3 ligadas (`qs-nothp`, `wallwatch`,
  `GTK_THEME=bn-adw`).

**Adaptações de NixOS**

| Onde | O quê |
|---|---|
| `scripts/mpris_players_processor.sh` | `/usr/bin/jq` → `jq` |
| 5 scripts | shebangs `#!/bin/bash`, `#!/usr/bin/bash`, `#!/bin/sh` → `#!/usr/bin/env …` |
| `recolor-adwaita` | ícones vêm de `/run/current-system/sw/share/icons`, não de `/usr/share`. E `cp --no-preserve=mode`: tudo que sai do `/nix/store` é só-leitura, então o segundo `cp -r … places` não conseguia escrever no diretório criado pelo primeiro, e o python não conseguia reescrever os SVGs |
| `select-wallpaper` | saiu o `plasma-apply-colorscheme` (não há KDE; D10) |
| `qs-nothp` | `/usr/bin/quickshell` → resolvido pelo PATH (o caminho do store muda a cada rebuild); `python` → `python3` |
| `shell.qml` | a faxina de processos órfãos não procura mais o `inotifywait` do banco do pacman |
| `nix/rice-sistema.nix` | acrescentado `gsettings-desktop-schemas` — sem ele o `gsettings` roda mas não acha esquema nenhum ("No schemas installed") e o `select-wallpaper` não troca gtk-theme/icon-theme |

**Diferenças de API do Quickshell 0.3.0 (a primeira que o log acusou)**

- `ScriptModel.comparisonMode` / `ObjectComparison` **não existem na 0.3.0** — conferido em
  `src/core/scriptmodel.hpp`, que só tem `values` e `objectProp`. Era erro fatal: o shell não
  carregava. Comentado nos 4 arquivos; com o `objectProp` que já estava lá a comparação segue
  por chave, que é o equivalente.
- `IpcHandler` com `signal` **funciona** na 0.3.0. A linha "Signal detected: wait" no log é um
  `qmlDebug` do próprio Quickshell (`src/io/ipchandler.cpp:257`), não um problema.

**Adaptações à máquina**

- `ResourcesService`: o upstream fixa `hwmon4` (CPU) e `hwmon3` (GPU). A numeração do hwmon não
  é estável e aqui o `hwmon4` é a pilha do mouse Bluetooth — por isso a barra mostrava **0 °C**.
  Agora os caminhos são resolvidos pelo **nome** do sensor (`k10temp`, `amdgpu`).
- `intel-rapl:0/energy_uj` é só-root neste kernel. O consumo em watts fica zerado e o FileView
  vai com `printErrors: false` pra não encher o log a cada ciclo.
- **Bateria escondida**, como o critério de aceite pede: o upstream pega `UPower.devices.values[0]`,
  que num desktop é o primeiro periférico listado — aqui, `battery_hidpp_battery_0`, o mouse. A
  barra mostrava "90". Agora a escolha é por `isLaptopBattery` (campo que o próprio Quickshell
  documenta como "use this to check if your device is a valid battery"); num desktop dá `null`,
  o módulo some e deixa de ocupar espaço no layout.

**Dois bugs do upstream corrigidos de passagem** (não são questão de NixOS)

1. `ControlCenterService.qml:434`: o `Connections` de `onIsRecordingChanged` apontava pro
   `GlobalSettings`, mas `isRecording` é do `GlobalData`. O handler nunca disparava — o ícone de
   gravação não se atualizava. O próprio Quickshell avisava no log.
2. `Bar.qml` e `NotificationPopups.qml` liam `monitor.activeWorkspace.hasFullscreen` sem guarda,
   e o monitor é `null` nos primeiros frames. Dava `TypeError` em todo início.

**Segurança**

- **D9 aplicada:** o `weather_fetcher.sh` não usa mais `http://ip-api.com/json` (HTTP sem TLS,
  visível e adulterável por quem estiver no caminho). As coordenadas vêm de
  `~/.config/rice/weather.conf`, criado na primeira execução. A previsão já era HTTPS
  (`api.open-meteo.com`) e continua igual.
- `lens.sh`: removido o modo `--legacy`, que subia o print pro **uguu.se** — host público, sem
  autenticação — só pra devolver a URL ao Google Lens. Sobrou o POST direto.

**Validação**

| Checagem | Resultado |
|---|---|
| Log do `qs` | **zero erros**; sobra só o `qmlDebug` "Signal detected: wait" |
| Pílulas de workspaces 1–9, ativo com destaque | ✅ |
| Recursos (CPU %, temperatura, RAM) | ✅ `51% \| 70 °C \| 5.3 GiB` — a temperatura só funcionou depois do conserto do hwmon |
| Mídia, data/hora **com segundos**, clima | ✅ |
| Ícones do centro de controle | ✅ 13 ícones, conferidos contra `referencia/00-barra-zoom-2x.jpg` |
| Bateria escondida | ✅ |
| Barra no `HDMI-A-1` (D8) | ✅ `hyprctl layers`: `quickshell:bar` em `1080 0 3440 40` |
| Trocar wallpaper retinge a barra | ✅ testado com um gradiente azul: `source` foi de `#5B423D` pra `#0B2C54` e a barra acompanhou **sem reiniciar o shell** (o `Theme.qml` observa o `colors.json`) |
| `recolor-adwaita` | ✅ 204 SVGs repintados |
| `wallwatch --refresh` | ✅ gera miniatura e `wallpapers.json` |
| Clima com coordenadas locais | ✅ |

**Pegadinha que vale lembrar:** o `qs ipc call` encontra a instância pelo **caminho da config**.
Subir com `qs -p ~/rice/quickshell` registra em outro caminho e todos os `qs ipc call` dos
atalhos falham com "No running instances". O jeito certo é `qs` sem argumento, usando o symlink
`~/.config/quickshell` — que é o que o `qs-nothp` do autostart faz.

**Problema em aberto para a Fase 8: o `qs` consome ~16–18% de CPU em repouso**, bem longe da
meta de 2%. O que já apurei:

- É a **thread principal do QML**, não a renderização: 2755 jiffies na main contra 121 na
  `QSGRenderThread`.
- **Não é a barra**: esconder a barra (`hideTopBar`) muda de 18,1% pra 16,4%.
- **Não é o polling de recursos**: subir o timer de 1 s pra 10 s não mudou nada (17,4%).
- **Não é enxurrada de eventos do Hyprland**: 6 eventos em 10 s.
- Suspeito principal: o `AudioService.qml:177` roda `pw-dump -m | jq -c --unbuffered .` e dá
  `JSON.parse` em tudo que sai. Medi **~18 KiB/s contínuos** mesmo **sem nenhum stream de áudio
  ativo** (`wpctl status` com Streams vazio).
- Ressalva: a máquina não estava ociosa de verdade durante as medições (Claude Code e Brave
  abertos), então o número real em repouso deve ser menor.

### Correções pós-Fase 3 (2026-11-21) ✅

Dois defeitos que o usuário encontrou usando a máquina. Ambos vieram do port, não do upstream.

**1. Nenhum atalho de workspace funcionava (`SUPER+1..9`, `SUPER+SHIFT+N`, `SUPER+L/H`)**

`hypr/hyprland/lua/utils/workspaces.lua` foi portado contra uma API de Lua que o **Hyprland
0.55.4 não tem**. Duas coisas inexistentes:

- `ws.addressable_name` — o campo **não existe** e devolvia `nil`. Como a função comparava
  `target_ws.addressable_name == active_workspace.addressable_name`, isso era sempre
  `nil == nil` → **verdadeiro**, então todo salto para um workspace já existente virava
  `previous_per_monitor`, ou seja, nada.
  Os campos reais de `HL.Workspace` estão em
  `/nix/store/…-hyprland-0.55.4/share/hypr/stubs/hl.meta.lua`:
  `active, config_name, fullscreen_mode, fullscreen_window, groups, has_fullscreen,
  has_urgent, id, is_empty, is_persistent, last_window, monitor, name, special,
  tiled_layout, visible, windows`.
- O seletor `"m~" .. arg` (fallback de quando o slot N ainda não existe no monitor) — o
  Hyprland **aceita a string sem reclamar e não faz nada**. Confirmado na mão: estando na ws 2,
  `hl.dsp.focus({ workspace = "m~2" })` responde `ok` e não sai do lugar, enquanto
  `workspace = "3"` troca na hora. Nada aparece no log, o que é o que tornava o bug invisível.

Conserto: comparar por `ws.id` e devolver o próprio objeto `HL.Workspace` ou um id numérico —
`HL.WorkspaceSelector` é `string|integer|HL.Workspace`, então os dois servem. O fallback do slot
inexistente virou `next_free_id()`, o menor id livre ≥ 1, que o Hyprland cria no monitor ativo.

A semântica **por monitor** do upstream foi mantida: `SUPER+N` é o **N-ésimo workspace deste
monitor**, não o workspace de id N. Testado com os dois monitores:

| Ação | Resultado |
|---|---|
| `SUPER+2` a partir da ws 2 (HDMI) | cria e foca a ws 3 |
| `SUPER+1` | volta pra ws 2 (slot 1 do HDMI) |
| `SUPER+3` | cria e foca a ws 4 |
| `SUPER+SHIFT+2` | move o kitty pra ws 3 e segue junto |
| `SUPER+L` / `SUPER+H` | 2 → 3 → 2, sem vazar pro outro monitor |

**2. Ponteiro fantasma congelado no meio da AOC**

`cursor:no_hardware_cursors = 1` veio do upstream, onde é contorno de NVIDIA. Esta máquina é
**amdgpu**, e com cursor por software o desenho vai pro framebuffer do monitor. A AOC (DP-1) só
tem o wallpaper — a barra, o desktop, as notificações e o OSD do Quickshell ficam **todos no
HDMI-A-1** (D8) —, então ela nunca recebe damage, nunca redesenha, e o último cursor desenhado
lá ficava parado na tela pra sempre. O `inactive_timeout = 5` piorava: o cursor some no monitor
ativo e o fantasma do outro continua.

Conserto: `no_hardware_cursors = 0`. O plano de cursor do hardware funciona nos dois monitores,
**inclusive na AOC com `transform = 1`** — `hyprctl monitors` passou a dizer
`hardwareCursorsInUse: true` nos dois.

**Para lembrar:** `hyprctl keyword` **não funciona** com config em Lua — responde
`keyword can't work with non-legacy parsers. Use eval.`. Para mexer em opção ao vivo:
`hyprctl dispatch '(function() hl.config({ cursor = { no_hardware_cursors = 0 } }) return hl.dsp.exec_cmd("true") end)()'`.
E `hyprctl dispatch` embrulha o argumento em `hl.dispatch(...)`, então o que você passa tem que
ser um `HL.Dispatcher` ou uma função — é assim que dá pra testar um bind direto:
`hyprctl dispatch 'require("hyprland.lua.utils.workspaces"):go(2)'`.

### Correção: as 9 pílulas da barra eram enfeite (2026-11-21) ✅

O usuário notou que a barra mostra 9 workspaces mas só dava para usar dois. Estava certo, e a
causa era o mesmo buraco do `m~N`.

**O que a barra espera.** `surfaces/bar/modules/Workspaces.qml` filtra os workspaces do monitor
focado, ordena por id e numera as pílulas pela **posição** (`groupStart + index + 1`), não pelo
id. O que falta para fechar 9 vira `_isPadding`: opacidade 0.35 e sem `MouseArea`. Ou seja, as
pílulas apagadas são placeholders de propósito — no upstream elas acendem conforme você cria os
workspaces, e o `m~N` dá conta de pular direto para o slot N criando o que faltar.

**Por que não dava.** Sem o `m~N`, o fallback que eu tinha posto (`next_free_id()`) devolvia o
menor id livre, não o slot pedido. E o Hyprland destrói todo workspace vazio que perde o foco,
então os slots nunca se acumulavam. Medido: estando na ws 2 do HDMI, `SUPER+5` criava a ws 3 e
**acendia a pílula 2**, não a 5.

**Conserto: 9 workspaces persistentes por monitor** (`rules/workspacerules.lua`). Ids em blocos
de 10 na ordem da lista de monitores — DP-1 fica com 1..9, HDMI-A-1 com 11..19. Os ids não
aparecem na interface, já que a barra numera por posição; o bloco existe só para cada monitor
ter faixa própria. A lista de monitores saiu de `monitors.lua` para `utils/monitores.lua`,
porque agora o workspacerules precisa dela também e os dois têm que concordar quando o
MonitorService reescrever o `monitors.json`.

**Dois ajustes que vieram junto:**

- `SUPER+N` estando já no workspace N **não faz mais nada**. O upstream devolvia
  `previous_per_monitor`, então apertar `SUPER+2` duas vezes jogava você de volta na 1. Com um
  workspace especial aberto o comportamento continua: `SUPER+N` refoca o normal e fecha o especial.
- `SUPER+L`/`SUPER+H` andam de slot em slot e **param nas pontas**. A lógica antiga criava um
  workspace novo ao passar do último não-vazio — que faz sentido com workspaces dinâmicos e
  nenhum com os 9 fixos. Antes do conserto, `SUPER+L` a partir do slot 1 criava um slot 10.
  `SUPER+MINUS` (new) agora vai para o primeiro slot vazio do monitor.

**Validação** (sondando `get_target_workspace` direto, sem depender do foco):

| Estando em | next | previous | slot 1 | slot 9 |
|---|---|---|---|---|
| slot 1 (ws 11) | slot 2 | **para** | **não faz nada** | slot 9 |
| slot 5 (ws 15) | slot 6 | slot 4 | slot 1 | slot 9 |
| slot 9 (ws 19) | **para** | slot 8 | slot 1 | **não faz nada** |

`grim` na barra confirma as 9 pílulas opacas e clicáveis, com a ativa em destaque.

**Pegadinha ao testar:** `input:follow_mouse = true`. Uma sequência de `hyprctl dispatch` que
troca de workspace mede errado se o usuário encostar o mouse no outro monitor no meio — o
monitor ativo muda e o "N-ésimo workspace deste monitor" passa a ser outro. Teste sondando a
função numa chamada só, não olhando o foco depois de cada dispatch.

### D10 — os dois monitores andam no mesmo slot (2026-11-21) ✅

Decisão do usuário: a área de trabalho da AOC vertical é **sempre a mesma** da Samsung. Trocar
de workspace troca nos dois ao mesmo tempo.

**Como.** `sincronizar_monitores()` em `utils/workspaces.lua`: depois de uma troca, lê em que
slot o monitor ativo caiu e leva os outros monitores para o slot de mesmo índice. É chamado por
`M:go` e por `M:move` quando `follow` é verdadeiro — num move silencioso você continua onde
estava, então os outros monitores não têm motivo para se mexer.

**O Hyprland não deixa trocar o workspace de um monitor que não está focado.**
`hl.dsp.focus({ monitor = "DP-1", workspace = 3 })` é aceito (responde `ok`) e **não faz nada** —
testado estando no HDMI. O que funciona é a sequência focar monitor → trocar workspace → voltar
o foco, que é o que a função faz. Ela só devolve o foco se chegou a sair do lugar.

Workspace especial aberto não sincroniza (sai cedo em `atual.special`).

**O clique na pílula também sincroniza.** `Workspaces.qml` disparava
`hl.dsp.focus({ workspace = <id> })` direto, o que trocaria só o monitor focado. Agora manda uma
função que faz o focus e chama o `sincronizar_monitores`. Vale lembrar que o `dispatch` do
Hyprland em modo Lua embrulha o argumento em `hl.dispatch(...)`, então dá para passar uma
`function() ... end` inteira.

**Validação**

| Ação | DP-1 | HDMI-A-1 |
|---|---|---|
| `SUPER+4` | slot 4 | slot 4 (foco) |
| `SUPER+7` | slot 7 | slot 7 (foco) |
| `SUPER+L` a partir do slot 1 | slot 2 | slot 2 (foco) |
| `SUPER+H` | slot 2 → 1 | idem, com foco |
| `SUPER+SHIFT+3` (move + segue) | slot 3 | slot 3 (foco) |

O foco volta para o monitor de origem em todos os casos, e a janela focada é restaurada ao
voltar para um slot que tinha janela.

### Animações do launcher (2026-11-21) ✅

O usuário pediu "animações no rofi". **Rofi não existe nesta máquina** — não está instalado, não
está no `nix/`, não tem `~/.config/rofi`. O launcher deste rice é o do Quickshell (`SUPER+SPACE`).
Confirmado com ele antes de mexer. (Para registro: o rofi mainline também não teria como atender
o pedido — o formato `rasi` não tem `transition` nem keyframe.)

**O que já existia e não precisava de nada:** `StyledListView` tem transições de `add`/`remove`/
`removeDisplaced` prontas, e o realce da seleção já anda com `highlightMoveDuration`. O
`ListLayout` expõe `animationsEnabled`, mas chega **desligado** do upstream — ligar faria a lista
inteira reanimar a cada tecla digitada na busca. Deixado como está; é uma propriedade só, se o
usuário quiser experimentar.

**1. Transição de página — era o buraco de verdade.** O `showItem` trocava de página com
`visible = false/true` seco. Agora `showItem(item, direction)`: a página que sai desliza no
sentido contrário ao da navegação e some, o swap acontece no meio com o `pageHost` já invisível
(por isso é `SequentialAnimation`, não duas animações concorrentes), e a que entra vem do lado
oposto. `push` = 1, `pop` = -1, reset = 0, que vira só um cross-fade.

**2. A animação de abrir/fechar do upstream nunca rodava.** Duas causas somadas:

- `scale: GlobalStates.showLauncher ? 1.0 : 0.95` com `Behavior`. O `LazyLoader` do
  `Launcher.qml` só cria o `LauncherWindow` quando `showLauncher` **já é** `true`, então o
  binding nascia valendo 1.0 — e `Behavior` não anima valor inicial. Trocado por animação
  explícita com `from`, que não depende de mudança de binding.
- Ao fechar, o `LazyLoader` destruía a janela no mesmo instante, antes de qualquer saída.

O conserto do fechamento tem uma sutileza: `active: showLauncher || closeHold.running` **não
funciona** — quando o handler de `showLauncher` roda, o binding do `active` já reavaliou para
`false` e a janela já morreu (medido: `layers=0` a 50 ms). Quem comanda o loader passou a ser uma
propriedade própria do `Scope`, que **só o timer desliga**. Reabrir durante a saída cancela o
timer e reaproveita a mesma janela, sem duplicar.

Abrir: 250 ms, sobe 16 px, `outQuint`. Fechar: 100 ms, `inQuad` — sair depressa é o que dá
sensação de resposta no ESC. O `closeHold` é curto de propósito: a layer toma o foco de teclado
como exclusivo, e segurá-la além da animação atrasaria a volta do foco pro aplicativo.

**3. As animações do launcher NÃO estão presas ao powersaver**, ao contrário do blur e da sombra
(regra 8 do CLAUDE.md). Blur e sombra custam a cada frame enquanto a superfície existe; estas são
250 ms na abertura e 100 ms na troca de página. E esta máquina fica em powersaver no dia a dia
(`isPowerSaverEnabled: true` no `store/settings.json`), então prendê-las ao powersaver seria
entregar o pedido com ele desligado.

**Validação** (`grim` na geometria da layer, média do canal R):

| Momento | Antes | Depois |
|---|---|---|
| imediatamente ao abrir | 24,1 | 30,0 (painel ainda transparente) |
| 60 ms | 24,1 | 27,9 (no meio do fade) |
| assentado | 24,1 | 27,1 |

Antes era chapado nos três, o que é a assinatura de não haver animação. Ciclo de vida:
`layers=1` a 50 ms do fechamento (animando), `layers=0` a 400 ms, foco de volta no kitty.
Reabrir no meio da saída deixa exatamente uma janela. Push e pop conferidos por print, sem nada
novo no `qs log`.

**Pegadinha ao medir:** a primeira medição deu chapada e eu li como prova do problema do
`LazyLoader`. Não era — o `isPowerSaverEnabled: true` estava zerando as durações, porque eu tinha
prendido as animações ao powersaver. A medição provava o gate, não o ciclo de vida. Antes de
medir animação aqui, confira o powersaver.

**Outra:** o launcher abre no monitor focado. Um `grim` com geometria fixa do ultrawide fotografa
o nada quando o foco está na AOC. Pegue a geometria do `hyprctl layers`.

### D11 — perfil de desempenho fixo, e Quickshell sem borders (2026-11-21) ✅

**Perfil de energia.** Decisão do usuário: desempenho máximo o tempo todo.
`powerprofilesctl set performance`. O `power-profiles-daemon` guarda o perfil em
`/var/lib/power-profiles-daemon/state.ini`, então sobrevive a reboot — não precisa de nada no
`configuration.nix`.

A máquina estava em `power-saver`, o que num desktop Ryzen sem bateria não faz sentido. Provável
resíduo do painel de energia do GNOME, de onde este sistema migrou; o PPD não troca de perfil
sozinho num desktop.

Isso destrava o visual, porque a cadeia inteira depende dele:

```
powerprofilesctl set performance
  → PowerProfiles.profile muda
  → PowerSaverService.qml:24 chama applyPowerSaverMode(false)
  → GlobalSettings.isPowerSaverEnabled = false   (store/settings.json)
  → HyprlandService grava json/powersaver.json { enabled: false }
  → hyprctl reload: decoration.lua:27 libera o blur do Hyprland
```

Conferido ponta a ponta: governor `performance`, `isPowerSaverEnabled: false`,
`powersaver.json` com `enabled: false`, `decoration:blur:enabled` e `decoration:shadow:enabled`
em `true`.

**Blur.** Não precisou de nada: o `layerrules.lua:14-22` já tinha `blur = true` para
`quickshell:.*`. Ele não aparecia porque as superfícies estavam **opacas** — 14 arquivos usam
`GlobalSettings.transparentize && !GlobalSettings.isPowerSaverEnabled`, e o powersaver ligado
caía no ramo opaco. Blur sobre superfície opaca não rende nada. Com o perfil em performance as
superfícies voltaram a ser translúcidas e o blur apareceu.

**Borders.** Novo `GlobalSettings.enableBorders`, padrão `false`, no mesmo estilo de
`enableShadow` e `enableRounding` (não existe no upstream). 48 contornos de frame viraram
`border.width: GlobalSettings.enableBorders ? 1 : 0`.

A separação foi entre **frame** e **estado**: contorno que só decora a borda de uma superfície ou
módulo sai; contorno que comunica alguma coisa fica. Ficaram de fora, de propósito:

- item selecionado e hover (`ListItemBackground`, alt-tab, systray, screenshare picker, emojis)
- campo de texto com foco (`Tasks`, `Unsplash`, `Wallhaven`, resposta de notificação)
- estado de controle (`StyledSwitch`, `StyledTabBar`, rede/bluetooth conectado)
- `NotificationItem.qml:59`, caso especial: o contorno vermelho de urgência crítica é sinal, não
  enfeite, então continua mesmo com `enableBorders` desligado — só o frame comum some

Sem isso não dá para ver o que está selecionado na lista do launcher.

**Validação.** `grim` na barra e no launcher: pílulas e painel sem contorno, translúcidos, com o
vermelho do wallpaper atravessando; o item selecionado do launcher mantém a borda. `qs log` sem
nada novo.

**Para lembrar:** `hyprctl getoption decoration:blur:enabled` responde pelo blur de **janelas**.
O blur das superfícies do Quickshell é outra coisa — vem do `layerrule`, e `hyprctl layers` não
mostra as regras aplicadas. Para conferir, olhe o `layerrules.lua` e tire print.

### D12 — soltar o mouse já tira o print (2026-11-21) ✅

Pedido: `SUPER + SHIFT + S` abre a seleção e, ao soltar o mouse, o print da área sai direto para
a clipboard.

**O atalho e quase todo o caminho já existiam.** `keybindings.lua:191` já chamava
`qs ipc call screencapture region`, e o modo `snapshot` do `ScreenCapture.qml` já termina em
`wl-copy --type image/png`. O que faltava era só o gatilho: o `onReleased` do `SelectionWindow`
apenas encerrava o arrasto, e a captura dependia de confirmar no Enter ou na barra de ferramentas.

Agora o `onReleased` chama o mesmo `selection.captureSelection()` do Enter, atrás de
`GlobalSettings.captureOnRelease` (novo, padrão `true`). Duas guardas:

- só dispara em **arrasto novo**; terminar de mover ou redimensionar uma seleção existente não
  captura, senão não dava para ajustar nada
- seleção menor que 8x8 é ignorada, para um clique seco não virar print de um pixel

Os modos continuam todos acessíveis, porque são escolhidos **antes** de arrastar, com 1-4 ou
TAB: arrastar com `ocr` selecionado solta o texto na clipboard, com `recording` começa a gravar,
e assim por diante. Press que o toolbar consome não chega ao `MouseArea` (ele tem `z: 99`), então
clicar nos botões não vira captura acidental.

**Bug do port que isso destapou: o diretório de destino nunca era criado.** O
`Paths.qml:Component.onCompleted` fazia `mkdir -p` só nos temporários; o `screenshotDir`
(`~/Imagens/Screenshots`, via `xdg-user-dir PICTURES`) ficava de fora. Sem ele o
`magick -crop` sai com 1 —

```
magick: unable to open image '/home/fall/Imagens/Screenshots/x.png': Arquivo ou diretório inexistente
```

— o `onExited` do `cropProcess` pula o `handleScreenshotSuccess`, e o print **não chega na
clipboard nem notifica**. Falha totalmente calada: nada no `qs log`. Corrigido com mais um
`mkdir -p` na mesma lista.

**Validação.** Dependências conferidas: `magick`, `grim`, `wl-copy`, `tesseract`, `notify-send`
presentes. Overlay abre e fecha limpo (`quickshell:regionSelector` nos dois monitores, ESC
encerra), sem nada no `qs log`. Caminho de clipboard testado ponta a ponta por
`qs ipc call screencapture full`, que usa o mesmo `handleScreenshotSuccess`: a clipboard saiu de
`text/plain` para `image/png`, voltou um PNG de 4520x1920, e o arquivo apareceu em
`~/Imagens/Screenshots/`.

**O que não deu para testar aqui:** o arrasto em si. Não há `ydotool` nesta máquina e o `wtype`
só faz teclado, então não dá para sintetizar botão do mouse. Tudo de `captureSelection()` para
baixo está verificado; o gatilho do `onReleased` precisa de um arrasto de verdade.

### Fase 4b — seletor de wallpaper em paralelogramo (2026-11-21) ✅

Seguindo `docs/SELETOR-WALLPAPER.md`. Janela própria, fora do launcher: `SUPER+W` não toca mais
na pilha de páginas dele.

**Entregue**

- `quickshell/surfaces/wallpaperselector/`: `SliceCard.qml`, `SliceCarousel.qml` e `HueStrip.qml`
  copiados de `componentes/` (skwd-wall v1, MIT, com o `LICENSE-skwd-wall-MIT.txt` junto), mais o
  `WallpaperSelector.qml` novo — `PanelWindow` em `WlrLayer.Overlay`, foco de teclado exclusivo,
  fundo a 45% de `bgBase` que fecha no clique, pílula no topo (faixa de cores + bolinhas de
  destaque + contador `n/total`) e o carrossel no centro.
- `scripts/wallwatch`: `hue_bucket()` e `buckets_for()` colados de `wallwatch_hue.py`. Cada item do
  `wallpapers.json` ganhou `"bucket"`; o cache fica em `~/.cache/bnsplit/wallpaper-hues.json`,
  chaveado pelo mtime da miniatura.
- `services/WallpaperService.qml`: `hueFilter` (-1 sem filtro, 0–11 matiz, 99 cinza), filtro por
  `bucket` no `filteredWallpapers`, `ext` e `bucket` nos `items`.
- Ligação: `GlobalStates.showWallpaperSelector`, `GlobalSettings.loadWallpaperSelector`, o
  `LazyLoader` no `shell.qml`, o `QsShortcut` `wallpaper-selector`, o alvo IPC homônimo e o
  `SUPER + W` do `keybindings.lua`. A página de wallpapers do launcher continua lá, por dentro dele.

**Correções de segurança e de comportamento**

- `secondaryAction` interpolava o caminho no `sh -c` (`select-wallpaper ${wp.image}`). Nome com
  espaço quebrava e nome com `;` executava comando. Virou argumento posicional. **Testado** com um
  arquivo chamado `teste com espaço e 'aspas'.jpg`: aplicou certo.
- **O carrossel abria no wallpaper errado** (11/52 em vez de 31/52). Numa layer do Wayland a
  largura só chega quando o compositor configura a superfície, então o `currentIndex` definido no
  `Component.onCompleted` era descartado. Agora existe `SliceCarousel.goTo()`, que só aceita com a
  lista medida e pula sem rolar a lista inteira; o `WallpaperSelector` tenta de novo a cada mudança
  de largura e de modelo.
- `AccentDots.qml` ganhou `dotSize` e `anchored`. Ele se dimensionava só pelas âncoras do pai, e
  numa `Row` nascia com largura zero — as bolinhas simplesmente não apareciam. O uso no launcher
  ficou idêntico ao de antes.
- `SliceCard`/`SliceCarousel` ganharam `fontScale` (as medidas do original são de 1080p; no
  ultrawide o selo e o nome do arquivo ficavam ilegíveis) e `lightMode`.

**Desempenho no iGPU** (`qs` medido por `/proc/<pid>/stat`)

| Situação | CPU |
|---|---|
| Em repouso, seletor fechado | ~15–20% (é a linha de base já conhecida, ver o problema em aberto da Fase 3) |
| Navegando no carrossel | ~46% |
| Navegando com powersaver ligado | ~31% |

O seletor **não deixa custo residual**: fechado, volta à linha de base. Com
`isPowerSaverEnabled`, o `lightMode` desliga a máscara em camada (`layer.enabled`) e zera o `skew`,
e a animação cai pra 200 ms — os cards viram retângulos retos. Os ~15–20% de base continuam sendo
o problema em aberto da Fase 3, não deste seletor.

**Decisões**

| # | Decisão | Motivo |
|---|---|---|
| D14 | O alvo IPC `wallpaper-selector` expõe `toggle`/`open`/`close`/`filter`. | O `filter` espelha a faixa de cores e é a única forma de testar o filtro nesta máquina: não há `ydotool` nem `wlrctl`, e o `wtype` só faz teclado — os chips respondem a `TapHandler`. Segue o padrão do alvo `alttab`, que já expõe as ações da superfície. |
| D15 | O `hueFilter` é zerado ao abrir e ao destruir o seletor. | O `filteredWallpapers` é compartilhado com a página de wallpapers do launcher, que abriria filtrada sem isso. |

**Novo pendente**

- **P8 — o Quickshell não está recarregando sozinho.** Mudar arquivo em `~/rice/quickshell/` (e até
  `touch quickshell/shell.qml`) não dispara reload no processo em execução; só o
  `qs ipc call launcher execute command.26` ("Reload Shell"). O `CLAUDE.md` assume que recarrega
  sozinho. Suspeita: o watcher não atravessa o symlink `~/.config/quickshell -> ~/rice/quickshell`.
  Investigar na Fase 8.

### Terminal: kitty.conf portado e padding (2026-11-21) ✅

O usuário notou que o prompt ficava colado no canto da janela e perguntou se a cor do terminal
deveria acompanhar o wallpaper.

**A cor já acompanhava.** Confirmado na marra: pintei o `background` do `colors.conf` de vermelho,
mandei `pkill -SIGUSR1 kitty` e a janela mudou na hora. O caminho inteiro funciona —
bnchroma → `~/.config/kitty/colors.conf` → `include` → SIGUSR1. O que **não** muda é o fundo:
`background` sai de `{{var.surface_base}}`, que é `#131313` fixo em `bnchroma/config.toml`. É de
propósito no upstream (o wallpaper tinge o degradê `col.1..16`, não os fundos). **O usuário pediu o fundo tingido**, então o
`background` (e o `color0` junto, senão descolaria dele) passou de `{{var.surface_base}}` pra
`{{col.2.hex}}` no `bnchroma/templates/kitty.conf` — com o wallpaper roxo de agora, `#15101E`.
Vale só pro kitty: o `bgBase` do shell continua `#131313`, fiel ao vídeo.

**O que faltava mesmo:** o `kitty.conf` do upstream nunca tinha sido portado na Fase 3. O usuário
estava com um `kitty.conf` de 77 bytes, só com o `include` que o `link-config` acrescentava — sem
fonte, sem padding, sem nada. Daí o prompt colado.

- Novo `kitty/kitty.conf` no repo, portado de `upstream/files/home/.config/kitty/kitty.conf`.
  Mudança proposital: `window_padding_width`/`single_window_padding_width` de 0/4 pra **16/16**
  (4 px colam o prompt no canto no monitor vertical; 16 foi escolha do usuário).
- `scripts/link-config` agora liga `~/.config/kitty/kitty.conf` pro repo (com backup `.pre-rice`)
  em vez de só acrescentar o `include` num arquivo do usuário. **Testado:** o `include colors.conf`
  relativo resolve certo mesmo com o `kitty.conf` sendo symlink — o kitty resolve pelo caminho que
  abriu, `~/.config/kitty/`.
- A fonte `JetBrainsMono Nerd Font` que o upstream pede existe aqui (confirmado no `fc-list`).

### Blur no terminal, e o perfil de energia tinha voltado pra power-saver (2026-11-21) ✅

**Achado antes de mexer no blur:** o `powerprofilesctl get` estava em **power-saver**, não em
`performance` como o D11 deixou. A cadeia do D11 funcionou direitinho a partir daí e desligou
blur e sombra no sistema inteiro (`powersaver.json` com `enabled: true`,
`decoration:blur:enabled` falso). Rodei `powerprofilesctl set performance` e tudo voltou sozinho.

A premissa do D11 de que o PPD guarda o perfil em `/var/lib/power-profiles-daemon/state.ini` e
que isso sobrevive a reboot **não se confirmou**. Se voltar a acontecer, a saída é fixar o perfil
na inicialização (`powerprofilesctl set performance` no `autostart.lua`) ou ligar
`GlobalSettings.forcePowerSaver` ao contrário. **Deixado em aberto; observar.**

**Blur no kitty.** Não faltava nada no Hyprland: o `decoration.blur` já está ligado e não há
`no_blur` para o kitty (só para `Xdg-desktop-portal-gtk`, `google-chrome` e títulos fixados).
O que faltava era alfa — blur atrás de janela opaca não rende nada, o mesmo que o D11 já tinha
descoberto nas superfícies do Quickshell.

- `kitty/kitty.conf`: `background_opacity` de 1 pra **0.85**.
- O `transparent_background_colors #262626@0.9` do upstream ficou comentado: ele só torna
  transparentes os pixels exatamente `#262626`, e o fundo daqui sai de `col.2` (tingido pelo
  wallpaper), nunca `#262626`. Era config morta.
- O `background_blur 1` continua, por fidelidade, mas quem borra aqui é o Hyprland — e ele
  desliga junto com o powersaver, então o modo de jogo continua limpo.
- `dynamic_background_opacity yes` já vinha do upstream: dá pra ajustar ao vivo com
  `CTRL+SHIFT+A` e depois `M`/`L`.

**Confirmado de quebra:** o kitty **relê o `kitty.conf` sozinho** quando o arquivo muda (o processo
`kitten __watch_conf__` cuida disso). Só o `colors.conf` é que precisa do `SIGUSR1`, porque não
está na lista observada — e é o bnchroma que manda.

### Animações mais rápidas (2026-11-21) ✅

Pedido do usuário: "mais rápidas, sem atraso quase nenhum, mas ainda perceptíveis". Mexe em dois
lugares independentes.

**Quickshell.** O `Theme.qml` ganhou `animationSpeed` (0.6), e a tabela `animations.duration`
inteira passou a ser derivada dele em vez de números soltos. Vale por dois motivos: fica um botão
só pra ajustar, e as **relações entre os tempos continuam valendo** em qualquer fator — o
`closeHold` do `Launcher.qml` é `duration.faster + 20` e o `closeDuration` do `LauncherWindow` é
`duration.faster`, então eles não desencontram.

| | upstream | agora (0.6) |
|---|---|---|
| `faster` | 100 | 60 |
| `fast` | 150 | 90 |
| `normal` | 200 | 120 |
| `standard` (abrir o launcher) | 250 | 150 |
| `slower` | 350 | 210 |

O `animDuration` do seletor de wallpaper, que estava fixo em 350/200 vindo do skwd-wall, passou a
sair da tabela (`slower` / `normal`), senão ficaria fora do compasso do resto.

**Hyprland** (`config/animations.lua`). A unidade do `speed` é o decissegundo. De `3` (300 ms) para:

- **camadas** (`layersIn`/`layersOut`: launcher, seletor, OSD, notificações) → `1.5` (150 ms),
  que são as que mais incomodam quando demoram;
- **janelas e workspaces** → `2` (200 ms).

Os leafs já desligados no upstream (`border`, `fade*`, `monitorAdded`) continuam desligados.

Conferido com `hyprctl -j animations`: `layersIn` 1.5, `windows` 2.0, `workspaces` 2.0.

### Tema do neovim seguindo o wallpaper (2026-11-21) ✅

Pedido do usuário: o LazyVim dele tinha que seguir a paleta do resto do sistema, **com sintaxe
colorida de verdade** (não monocromática) e **retingindo ao vivo**.

**O problema de fundo.** O bnchroma entrega um degradê de **um tom só** — 16 passos de
luminosidade da cor de origem. Um tema montado só com isso fica monocromático, e `string`,
`função` e `variável` viram a mesma cor. Era a escolha que eu tinha oferecido e que o usuário
recusou, com razão.

**A saída:** não gerar tema nenhum. O **tokyonight já vem com o LazyVim** (está no `lazy-lock.json`,
junto do catppuccin) e expõe `on_colors`/`on_highlights`, que deixam trocar a paleta por código.
Então o tema inteiro dele — treesitter, LSP, lualine, noice, todos os plugins — é preservado, e a
gente só **gira o matiz da paleta** até cair no tom do wallpaper. Zero plugin novo, zero rede.

**Peças**

- `bnchroma/templates/nvim.json` → `~/.cache/bnsplit/nvim-palette.json`, com `source` e os 16
  degraus. **Sem `command`**: quem observa o arquivo é o próprio neovim.
- `nvim/bnchroma/lua/bnchroma/init.lua`: plugin local (o lazy aceita `dir = ...`), com a
  matemática de cor, o `on_colors`/`on_highlights` e o observador.
- `nvim/plugins-bnchroma.lua`: a spec do lazy, ligada em
  `~/.config/nvim/lua/plugins/bnchroma.lua` pelo `link-config`. O
  `lua/plugins/colorscheme.lua` antigo (que fixava o `nord`) virou `.pre-rice`.

**Decisões de cor, cada uma por um motivo que apareceu testando**

| # | Decisão | Motivo |
|---|---|---|
| D16 | Girar o matiz da paleta do tokyonight em vez de gerar um tema. | O degradê de um tom só não distingue sintaxe; o tokyonight já tem contraste resolvido e cobertura de plugin que eu não ia reproduzir à mão. |
| D17 | **A luminância é preservada no giro**, não o `L` do HSL. | Girar só o matiz deixou `Type` em `#292bdf`, azul escuro demais pra ler: em HSL, azul e ciano com o mesmo `L` têm brilho percebido muito diferente. Agora o `L` é achado por busca binária até bater a luminância relativa (WCAG) da cor original. O mesmo `Type` virou `#acacf3`. |
| D18 | Erro, aviso, info, dica, git e diff **não giram**. | São cor com significado, não estilo. Vermelho de erro girado para verde troca o recado. |
| D19 | Comentário e bordas com saturação limitada a 22%. | Num wallpaper forte, o degrau 8 do degradê sai vivo o bastante pra competir com a sintaxe — o oposto do que um comentário é. No teste com origem roxa saturada, o comentário saiu `#7e1dd7`; com o teto, `#7b5f95`. |
| D20 | Cor de origem com saturação abaixo de 5% não gira nada. | Matiz de cinza é ruído: giraria a paleta por um ângulo aleatório, sem relação com a tela. Os **fundos continuam saindo do degradê** mesmo nesse caso, que é o que faz o editor casar com o terminal. |

**Retingir ao vivo:** `vim.uv.fs_poll` de 1 s no arquivo da paleta (um `stat` por segundo), e ao
mudar reaplica o colorscheme. `fs_poll` e não `fs_event` de propósito: o bnchroma reescreve o
arquivo, e observador de inode para de disparar quando o arquivo é substituído.

**Testado** com nvim headless: paleta trocada por fora com o editor aberto, `Normal` do fundo saiu
de `#191915` para `#180628` sem reiniciar. E o giro conferido numa origem saturada — `Function`
roxo, `String` verde, `DiagnosticError` continuando vermelho.

**Nota:** o wallpaper de agora tem saturação de 9,7% na cor de origem, então o giro é discreto.
Com um wallpaper mais colorido a diferença fica óbvia.

### Fundo do terminal no tom mais escuro do wallpaper (2026-11-24) ✅

O fundo do kitty saía de `{{col.2.hex}}`, o degrau 2 do degradê do bnchroma. Só que esse degradê
tem **um tom só** — o da cor de origem, que é a cor de *destaque* do wallpaper. Numa tela
verde-escura com um pôr do sol laranja, a origem é o laranja e o fundo saía marrom: um tom que não
está na tela. O pedido do usuário é que o fundo seja sempre o **tom mais escuro do wallpaper**.

**Peça nova:** `scripts/dark-bg` (python3 + Pillow, que o `wallwatch` já usava).

1. Reduz o wallpaper (`~/.cache/bnsplit/wallpaper-webp`) a 256 px e quantiza em 24 cores.
2. Descarta quem ocupa menos de **1,5%** da tela — sem esse piso, uma sombra de uns poucos pixels
   decide o matiz do terminal inteiro.
3. Pega a de menor luminância percebida.
4. Prende o `L` do HSL entre **0,045 e 0,13** e corta a saturação em **0,60**.

A faixa de `L` é o que mantém o terminal legível nos dois extremos: wallpaper de neve, onde o tom
mais escuro é um cinza claro, e wallpaper com tarja preta, onde ele é `#000000` cravado.

**Como entra na cadeia**

| Arquivo | Papel |
|---|---|
| `scripts/select-wallpaper` | `apply_colors()` chama o `dark-bg` **depois** do bnchroma |
| `~/.config/kitty/colors-bg.conf` | o `dark-bg` escreve `background` e `color0` |
| `kitty/kitty.conf` | `globinclude colors-bg.conf` **depois** do `include colors.conf` — o kitty aplica na ordem, então o último vence. `globinclude` e não `include` pra não reclamar antes da primeira troca de wallpaper |
| `bnchroma/templates/kitty.conf` | o `col.2` continua lá, agora só como fallback do primeiro arranque |
| `~/.cache/bnsplit/dark-bg` | o hex sozinho, pra quem mais quiser |

**Decisões**

| # | Decisão | Motivo |
|---|---|---|
| D21 | Arquivo de override (`colors-bg.conf`) em vez de um template do bnchroma. | O bnchroma só sabe renderizar o degradê da cor de origem; esta cor não sai dele. Um template não teria de onde tirar o valor. |
| D22 | O fundo do neovim vem no **mesmo** `nvim-palette.json`, carimbado pelo `dark-bg` depois do bnchroma. | O plugin observa UM arquivo e reage à mudança dele. Num arquivo à parte haveria corrida: o `fs_poll` dispararia na paleta nova e leria o fundo velho. O editor tem que casar com o terminal — fundo diferente vira moldura dentro da janela. |
| D23 | `bg_dark`/`black` do neovim = o mais escuro entre `g[1]` e o fundo novo. | O degrau 1 do degradê pode acabar mais claro que o fundo; aí o "ainda mais escuro" do tokyonight ficaria mais claro que o normal, invertendo a hierarquia. |

**Testado** no wallpaper de agora (96% preto): o bnchroma deu `#191715` de `col.2` e o `dark-bg` deu
`#0B0B0B`. O `globinclude` foi conferido no fonte do kitty 0.49.1 (`conf/utils.py:297`): usa a mesma
base de caminho do `include` e some em silêncio quando não casa nada.

### Ilha de cotações da bolsa (2026-11-25) ✅

Ilha nova na barra, entre o **Resources** e o **visualizador de mídia** — o vão vazio do meio, a
pedido do usuário. A largura não é fixa: sai da geometria dos vizinhos
(`workspaces.baseWidth + gap + resources.baseWidth + gap` até `W/2 − dateTime.baseWidth/2 −
mpris.baseWidth − 2·gap`), então ela se reajusta sozinha quando o cava liga ou desliga (o módulo de
mídia vai de 64 pra 101 px) ou quando muda o número de workspaces. Tudo nessa conta usa `baseWidth`,
nunca `implicitWidth`, pra ilha não ser arrastada quando um vizinho **expande**.

**Peças**

| Arquivo | Papel |
|---|---|
| `scripts/stocks_fetcher.py` | Busca, só stdlib. Modos `--quote` / `--history` / `--validate`, JSON no stdout |
| `services/StocksService.qml` | Timers, cache do histórico, persistência, formatação pt-BR |
| `surfaces/bar/modules/Stocks.qml` | A ilha (`BarModule`): lado a lado ou rotação |
| `surfaces/bar/modules/stocks/StocksPopup.qml` | O popup: abas Tickers e Ajustes |
| `surfaces/bar/modules/stocks/StocksSparkline.qml` | Mini gráfico (`Shape`, receita do `MultiChart`) |
| `lib/ColorUtils.js` | `harmonize()` — nova |
| `Paths.qml`, `shell.qml`, `Bar.qml`, `GlobalIpc.qml`, `GlobalShortcuts.qml` | fiação, tudo aditivo |

Persistência em `~/.local/state/quickshell/stocks.json`, fora do diretório da config.
**Nenhuma mudança no Nix:** o `python3` do `rice-sistema.nix` já basta (stdlib só).

**O que os testes com curl e na tela mostraram**

| # | Achado | Consequência |
|---|---|---|
| — | Yahoo responde **429 sem `User-Agent`** — e **também com a string de Chrome completa**. UA curto passa. | `USER_AGENT = "Mozilla/5.0 (X11; Linux x86_64)"`, com comentário pra ninguém "melhorar" |
| — | `meta.regularMarketDayHigh/Low`, `regularMarketVolume` e até `fiftyTwoWeekLow` vieram **0.0** na PETR4.SA | máx/mín do dia, volume e 52 semanas são **calculados das séries**, não lidos do meta |
| — | Em range agregado (`2y`/`1wk`) o **último candle** vem com `open/high/low/volume = 0.0` e só o `close` válido | `_clean()` descarta preço `<= 0`; sem isso a mínima de 2A e 10A saía **0,00** |
| — | brapi.dev grátis: sem token, `ratelimit-limit: 20` por janela (~1 min), concorrência 1, histórico incluído, **só B3** | fallback sequencial e restrito a `.SA` |
| D24 | `changePct` saiu dos toggles | A % é parte fixa do formato compacto da ilha; o toggle não tinha efeito nenhum |
| D25 | Rótulo de pregão (`sessionLabel`) separado do `anyMarketOpen` | Cripto não tem sessão. Juntos, o cabeçalho dizia "Mercado aberto" de madrugada com a B3 fechada. O `anyMarketOpen` segue valendo pro **intervalo** (cripto se mexe de madrugada) |

**Quatro bugs achados na tela, não no código**

1. **Variação com 4 casas** (`−R$ 0,7500`): as casas saíam do próprio delta, e 0,75 < 1 caía na regra
   de cripto barata. Agora vêm do **preço** do papel (`priceDecimals()`).
2. **`stale` nunca disparava.** `Date.now()` dentro de um binding não reavalia — passagem de tempo
   não notifica propriedade nenhuma. Medido: buscador quebrado de propósito e a ilha seguia acesa
   depois de 2,5 min. Resolvido com um tick de 15 s (`_now`) como dependência reativa.
3. **Edição externa do `stocks.json` entrava só às vezes.** O `reload()` do `FileView` é assíncrono,
   então ler `text()` logo depois dele pegava o conteúdo antigo — corrida. Virou binding (`_rawState`),
   que é como o `GlobalSettings` já fazia.
4. **Largura travava se o vão mudasse no meio da animação** de abrir/fechar (o `to:` das sequências é
   lido uma vez só): ficava `base=907` com `implicit=904`, e não se corrigia mais. Mesmo par de
   handlers que o `MprisPlayers` usa. Reproduzido antes e depois pra confirmar que era isso.

Também: a sparkline sumia com 4 tickers — o `RowLayout` a espremia a zero. `Layout.minimumWidth`
resolve, e quem cede é o texto das estatísticas, que tem elide.

**Testado**: PETR4/VALE3/^BVSP/BTC-USD/AAPL/VOO/IVVB11, os 10 períodos, ticker inexistente (404 com
mensagem), fallback do brapi (com o Yahoo quebrado de propósito), arquivo de estado ausente,
corrompido e editado ao vivo, ticker sem cotação (esmaecido com travessões) e dado velho (último
valor **mantido** e esmaecido). CPU: A/B com e sem a ilha deu **a mesma leitura** — ela não custa
nada mensurável; os ~14,5% em repouso são do visualizador do cava, pré-existentes.

### Ilha de bolsa: carrossel (2026-11-25) ✅

O modo lado a lado repartia o vão em **partes iguais**, então com 4 tickers cada célula ficava com
~227 px: o texto era elidido e a sparkline chegava a ser espremida até sumir (`Layout.minimumWidth`
resolveu esse caso, mas o aperto continuava). O usuário pediu fita rolando da direita pra esquerda,
devagar.

**Modo `marquee`, agora o padrão.** Cada ação ocupa a **largura natural** do conteúdo
(`StockCell.implicitWidth` vem do `cellContent`), então nada é cortado. O laço são N cópias da
sequência lado a lado com um `offset` que anda módulo o comprimento de uma cópia; quando dá a volta,
as cópias trocam de papel e a emenda não aparece. Uma `Row` invisível (`sequenceMetrics`) mede a
volta — medir na primeira cópia visível daria dependência circular com o `x` dela.

Para e volta pro começo com o mouse em cima, com a ilha aberta, em tela cheia (`compactBar`) e no
modo economia. A roda do mouse empurra a fita na mão.

**O custo foi o ponto difícil.** Primeira versão com `FrameAnimation` (anda a cada frame):

| | CPU do `qs` |
|---|---|
| fita parada | 14,5% |
| `FrameAnimation` (100 fps) | **23,5%** |
| timer 30 fps | 17,7% |
| timer 20 fps | 16,5% |
| timer 15 fps | 16,1% |

A causa é a soma de duas coisas desta máquina: a tela é **100 Hz** e o `PanelWindow` da barra é
ancorado nos **quatro lados** (superfície de 3440x1440), então cada repintura compõe a tela inteira.
A 22 px/s, 100 fps avança 0,22 px por frame — gasto puro. Abaixo de 20 fps o ganho some e o passo
começa a aparecer, então o `interval` mira um **passo de ~1 px** e fica preso entre 30 e 15 fps:
`Math.max(33, Math.min(66, 1100 / marqueeSpeed))`. O passo sai do tempo decorrido de verdade (com
teto de 0,25 s pra não dar salto ao voltar de uma pausa), não do `interval`.

**Resultado: +2,2% de CPU** (14,5% → ~16,7%) com a fita rolando — contra +9% da primeira versão.
Ainda é o preço de ter algo animado na barra o tempo todo; por isso a fita para em tela cheia e no
modo economia, que são os momentos em que o `CLAUDE.md` exige o PC livre.

Velocidade configurável no popup: Lenta (12) / Devagar (22, padrão) / Média (35) / Rápida (55) px/s.

**Verificação**: emenda conferida com 16 amostras cobrindo mais de uma volta (velocidade em 55 pra
encurtar o ciclo) — a densidade de conteúdo nos três terços da ilha ficou entre 730 e 1175, sem
nenhum quadro com buraco.

**Não verificado**: a pausa no hover. `hyprctl dispatch movecursor` **teleporta o cursor sem gerar
evento de ponteiro** pra superfície — confirmado por teste diferencial: nem o realce dos ícones do
Centro de Controle (código conhecido e funcionante) reagiu ao teleporte. Não há `ydotool`/`wlrctl`
nesta máquina pra injetar movimento real. A pausa usa o mesmo `isHovered` do `BarModule` que o modo
rotação já usava; falta o usuário confirmar passando o mouse.

---

## Barra contínua (branch `barra-continua`, 28/11/2026)

Troca só da camada visual: a barra sai das ilhas flutuantes e vira uma faixa única colada no topo e
nas laterais. Nenhuma feature muda — mesmos módulos, mesma ordem, mesmos cliques, scrolls e popups.
O `master` continua com as ilhas.

**A referência foi medida, não olhada.** A imagem (`referencia-barra-continua.webp`, 1568x41) é um
recorte de uma tela de ~1920, fator ~0,82. Do pixel saiu:

| | Referência (convertida) | Implementado |
|---|---|---|
| Altura da faixa | ~40 px | 40 (`barHeight`) |
| Altura do segmento | ~30 px | 30 (`barModuleBaseHeight`, era 36) |
| Folga vertical | ~5 px de cada lado | 5 |
| Alfa da faixa | ~0,85 sobre o wallpaper | 0,88 (`opacities.barBackground`) |
| Fundo do segmento | +4 a +6 de luminância sobre a faixa | +6 medido no resultado |
| Canto côncavo | cor da faixa descendo ~6 px nas pontas | 12 px de raio (`barCornerRadius`) |
| Ícones de status | sem fundo de grupo (do x=1200 ao 1545 a diferença é 0,0) | `showSegment: false` |

**Layout B (grupos centrados).** Na referência o bloco central vai de x=376 a 1190 de 1568 — centro
em 783 contra 784 da tela. No 3440 daqui o bloco ficou em 1349..2089, centro 1719 contra 1720.

**A mudança estrutural.** O `BarModule` era pílula *e* painel: o mesmo retângulo crescia de
`baseWidth`x36 pra `expandedWidth`x`expandedHeight`. Numa faixa contínua o segmento mora numa `Row`
e não pode crescer sem empurrar os vizinhos, então o painel saiu de dentro do módulo: o
`BarPopup` é um só pra barra inteira, lê `expandedContent`/`expandedWidth`/`expandedHeight` do
módulo ativo e ancora na borda de baixo da faixa, centrado nele. Funciona porque `Component` captura
o escopo onde foi declarado — o conteúdo continua enxergando o `root` do módulo instanciado lá.

**A abertura é uma gaveta.** O painel encosta na faixa (topo reto, cantos de baixo arredondados) e
sai da boca do segmento clicado: largura e altura crescem juntas, comandadas por um escalar só
(`reveal`), do tamanho do segmento até o tamanho cheio, centradas no módulo. Medido na abertura do
clima: 58x0 → 152x190 → 266x421 → 290x470, com o centro parado em 2089 o tempo todo. O segmento some
por inteiro enquanto isso — conteúdo com `opacity` (não `visible`, senão os módulos que tratam o
próprio clique parariam de fechar pelo mesmo lugar que abriram) e fundo junto.

Quatro coisas aí custaram iteração e é melhor não desfazer:

- **Um escalar só comanda os dois eixos.** Além de largura e altura nunca saírem de passo, a
  geometria fica certa qualquer que seja a ordem em que o `shown` e o `open` chegam — se o `open`
  vier primeiro, o `reveal` começa a andar com tamanho zero e não se vê nada até o módulo chegar.
- **Nada anima no `x`.** Um `Behavior on x` pegava a primeira colocação e arrastava o painel da
  posição antiga até a âncora nova, atravessando a tela. Seguir o módulo com ele aberto continua
  suave de graça: quem move a âncora é a largura do módulo, que já é animada.
- **O conteúdo fica centrado na largura animada**, não encostado à esquerda, senão escorrega pro
  lado junto com a borda enquanto o painel abre. Em tamanho cheio e preso no topo: quem revela é o
  corte, e seguir a altura faria os layouts de dentro recalcularem a cada quadro.
- **A emenda com a faixa (`BarCorner` invertido) mora FORA do painel, encostada nele.** Por cima ela
  somava opacidade com o painel e deixava um crescente escuro no canto — e era geometria inútil:
  casquinha preenchendo o vão mais canto arredondado, na mesma cor, dão o canto quadrado. Fora, as
  arestas são retas em coordenada inteira, que não têm suavização pra deixar fresta (duas bordas
  suavizadas encostando deixam uma, e o desktop aparecia por ela como um fio claro).

O centro do módulo ativo é calculado com a cadeia explícita (`contentRow.x + grupo.x + módulo.x`) e
**não** com `mapToItem`: `mapToItem` não é property e não reavaliaria o binding quando um vizinho
muda de largura e empurra o módulo — o que acontece toda vez que a mídia vira visualizer.

Caiu junto: as gambiarras de `animWidth` do `MprisPlayers` e do `Stocks` (não existe mais animação
de morph que quebre o vínculo com o `baseWidth`) e o `enableClickToExpand: !isExpanded` dos demais
módulos — clicar no segmento de novo agora fecha o popup.

**A ilha de cotações ganhou largura estável** (`barStocksEntryWidth`/`barStocksMarqueeWidth`): ela
está no bloco central, e largura vinda do conteúdo arrastaria o relógio a cada atualização de preço.

**Checklist fechado.** Os popups (ações, recursos, relógio, clima, centro de controle com tray)
foram conferidos por IPC + print, e o log ficou sem erros.

Dois itens não dava pra testar daqui e o usuário confirmou na mão, os dois funcionando: o realce de
hover do segmento e o módulo de mídia com algo tocando (visualizer, transição e clique direito).

Por que não dava: `hyprctl dispatch movecursor` teleporta o cursor **sem gerar evento de ponteiro**
pra superfície — a mesma limitação já registrada no carrossel, confirmada de novo aqui por teste
diferencial (a luminância do segmento sob o cursor ficou idêntica à de sem cursor). E não há
`mpv`/`playerctl` nesta máquina pra provocar um player; instalar dispararia rebuild do sistema.

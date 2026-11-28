# ============================================================================
# rice-sistema.nix — módulo NixOS do port do shell bnsplits.
#
# Como entra no sistema (ver docs/ESTADO.md, decisão D7): este repo NÃO usa
# home-manager. Tudo que é pacote vem por aqui, em environment.systemPackages
# e fonts.packages; tudo que é arquivo de configuração vai pro $HOME por
# symlink, criado pelo `scripts/link-config` deste repo.
#
# No /etc/nixos/configuration.nix, acrescente ao imports:
#     /home/fall/rice/nix/rice-sistema.nix
#
# Este arquivo evita de propósito tudo que o ./hyprland.nix já define
# (programs.hyprland, xdg.portal, security.polkit, kitty, wl-clipboard).
# ============================================================================
{ config, pkgs, lib, ... }:

let
  usuario = "fall";
  repo = "/home/${usuario}/rice";

  # --------------------------------------------------------------------------
  # Quickshell. O derivation do nixpkgs (0.3.0) não traz qt6.qt5compat, e
  # components/SymbolicIcon.qml importa Qt5Compat.GraphicalEffects — sem isso
  # o shell nem carrega. O wrapQtAppsHook do pacote põe o módulo no
  # QML_IMPORT_PATH a partir do buildInputs.
  # --------------------------------------------------------------------------
  quickshell = pkgs.quickshell.overrideAttrs (o: {
    buildInputs = o.buildInputs ++ [ pkgs.qt6.qt5compat ];
  });

  # --------------------------------------------------------------------------
  # Python dos scripts em quickshell/scripts/. O upstream pede também o
  # python-pillow-jpegxl-plugin, que não existe no nixpkgs; o equivalente mais
  # próximo é o jxlpy, de API diferente (ver docs/deps.md).
  # O opencv4 é pesado (~1 GB) e só o rect_detector.py usa — está isolado na
  # lista abaixo pra ficar fácil de tirar se incomodar.
  # --------------------------------------------------------------------------
  python = pkgs.python3.withPackages (ps: with ps; [
    requests
    watchdog
    pillow
    dbus-python
    pygobject3
    psutil
    opencv4
  ]);

  # --------------------------------------------------------------------------
  # Fontes que o Theme.qml pede e o nixpkgs não tem. Vieram do upstream pra
  # assets/fonts/ — só as variáveis, que registram o nome de família certo
  # ("Google Sans Flex", "Open Runde", "Outfit"); as estáticas do upstream
  # registram "Google Sans Flex 24pt" e companhia, que o Theme não usa.
  # Fonte não muda em runtime, então vai pro store mesmo (sem symlink).
  # --------------------------------------------------------------------------
  fontesDoUpstream = pkgs.runCommandLocal "rice-fontes" { } ''
    mkdir -p $out/share/fonts/truetype $out/share/fonts/opentype
    cp ${../assets/fonts}/GoogleSansFlex/*.ttf $out/share/fonts/truetype/
    cp ${../assets/fonts}/Outfit/*.ttf         $out/share/fonts/truetype/
    cp ${../assets/fonts}/OpenRunde/*.otf      $out/share/fonts/opentype/
  '';

  # --------------------------------------------------------------------------
  # Cava — alimenta o visualizer da ilha de mídia (services/CavaService.qml).
  # O config é gerado aqui e vai pro /nix/store; o Quickshell só lê, via
  # `cava -p`. O ~/.config/cava do usuário fica intocado de propósito.
  #
  # O número de barras é a única coisa que precisa bater dos dois lados, então
  # sai daqui e chega no QML pela BN_CAVA_BARS — a largura da ilha é calculada
  # em cima dele. O framerate é o do visualizer, não o da bar.
  # --------------------------------------------------------------------------
  cavaBarras = 14;
  cavaFramerate = 45;

  cavaConfigIlha = pkgs.writeText "cava-ilha.conf" ''
    [general]
    framerate = ${toString cavaFramerate}
    bars = ${toString cavaBarras}
    autosens = 1

    [input]
    method = pipewire
    source = auto

    [output]
    method = raw
    raw_target = /dev/stdout
    data_format = ascii
    ascii_max_range = 1000
    bar_delimiter = 59
    channels = mono
    mono_option = average

    [smoothing]
    noise_reduction = 77
  '';

  bnchroma = pkgs.callPackage ./pkgs/bnchroma.nix { };
  bnclip = pkgs.callPackage ./pkgs/bnclip.nix { };

  # Modo gamer. Precisa do quickshell (pelo `qs ipc`) e do caminho do repo
  # (pelos scripts auxiliares que ele religa).
  # O monitor principal é fixo e não heurística: "o focado na hora de ligar"
  # desligava a tela errada quando o mouse estava na outra. É a mesma escolha
  # do hypr/hyprland/lua/utils/monitores.lua (decisão D8), e dá pra sobrepor
  # na mão com GAMER_MAIN_MONITOR.
  gamer-mode = pkgs.callPackage ./pkgs/gamer-mode.nix {
    inherit quickshell repo;
    monitorPrincipal = "HDMI-A-1";
  };
in
{
  # ==========================================================================
  # Serviços que as superfícies do shell consomem por D-Bus
  # ==========================================================================

  # Quickshell.Services.UPower — 6 QMLs importam. Num desktop sem bateria
  # ainda é o que expõe o estado de energia e os dispositivos (mouse BT).
  services.upower.enable = true;

  # Base do modo powersaver (PowerProfilesService.qml).
  services.power-profiles-daemon.enable = true;

  # Montagem de mídia removível; o udiskie é o cliente de bandeja.
  services.udisks2.enable = true;

  # Gravação de tela. Precisa ser o módulo: só ele instala o wrapper com as
  # capabilities necessárias pra captura sem root.
  programs.gpu-screen-recorder.enable = true;

  # ddcutil (brilho de monitor externo pelo OSD). Precisa do barramento I²C
  # e do usuário no grupo i2c.
  hardware.i2c.enable = true;
  users.users.${usuario}.extraGroups = [ "i2c" "gamemode" ];

  # ==========================================================================
  # Modo gamer
  # ==========================================================================
  # O programs.gamemode e o programs.gamescope já vêm do /etc/nixos/hyprland.nix,
  # com renice, amd_performance_level e gpu_device (a iGPU é card1) ajustados.
  # O que falta é o gancho: quando o gamemoded entra, o modo gamer entra junto.
  #
  # Caminho absoluto do store de propósito — o gamemoded não enxerga o PATH da
  # sessão, então `gamer-mode` solto aqui não resolveria.
  programs.gamemode.settings.custom = {
    start = "${gamer-mode}/bin/gamer-mode on";
    end = "${gamer-mode}/bin/gamer-mode off";
  };

  # ==========================================================================
  # Variáveis de sessão
  # ==========================================================================
  environment.sessionVariables = {
    # Onde ficam os scripts auxiliares ($BN_SCRIPTS no upstream). O env.lua do
    # Hyprland repete isso na Fase 2, pra valer também em quem o Hyprland sobe.
    BN_SCRIPTS = "${repo}/scripts";

    # Config e número de barras do cava da ilha de mídia (ver o let acima).
    BN_CAVA_CONFIG = "${cavaConfigIlha}";
    BN_CAVA_BARS = toString cavaBarras;

    # Decisão D10: qt6ct no lugar do "kde" do upstream, que arrastaria o
    # kdePackages.plasma-integration junto.
    QT_QPA_PLATFORMTHEME = "qt6ct";

    XCURSOR_THEME = "Bibata-Modern-Ice";
    XCURSOR_SIZE = "24";
  };

  # ==========================================================================
  # Fontes
  # ==========================================================================
  fonts.packages = with pkgs; [
    roboto                      # Theme.fontFamilies.text
    noto-fonts
    noto-fonts-color-emoji      # .emoji
    nerd-fonts.jetbrains-mono   # .monospace ("JetBrainsMono NF")
    material-symbols            # .material ("Material Symbols Sharp")
    fontesDoUpstream            # .main, .runde, .outfit
  ];

  # ==========================================================================
  # Pacotes
  # ==========================================================================
  environment.systemPackages = [
    quickshell
    python
    bnchroma
    bnclip
    gamer-mode
  ] ++ (with pkgs; [
    # --- jogos ---
    amdgpu_top            # uso de GPU por processo, pra medir os dois modos

    # --- wallpaper e cor ---
    awww                  # ex-swww; o upstream usa `awww img --transition-type none`

    # --- captura, OCR e imagem ---
    grim
    slurp
    imagemagick
    ffmpeg
    tesseract             # já vem com o idioma eng
    libjxl
    file

    # --- entrada e área de transferência ---
    wtype                 # cola emoji/texto do launcher
    # wl-clipboard já vem do ./hyprland.nix

    # --- utilidades que os scripts e serviços chamam ---
    jq                    # mpris_players_processor.sh
    fd                    # busca de arquivos do launcher
    fzf
    inotify-tools         # dispara hyprctl reload quando os JSONs mudam
    libnotify             # notify-send
    libqalculate          # binário qalc, página calculadora
    zenity
    xdg-utils
    glib                  # binário gsettings
    # Sem isto o `gsettings` existe mas não acha nenhum esquema ("No schemas
    # installed"), e o select-wallpaper não consegue trocar gtk-theme/icon-theme.
    gsettings-desktop-schemas
    dconf
    procps
    psmisc
    iputils               # ping do módulo de rede
    util-linux
    zoxide

    # --- áudio ---
    cava                  # visualizer da ilha de mídia (services/CavaService.qml)

    # --- hardware ---
    brightnessctl
    ddcutil
    udiskie

    # --- ecossistema Hyprland ---
    hyprsunset            # filtro de luz azul do centro de controle
    hyprpicker            # color picker
    hyprshutdown
    hypridle              # Fase 6

    # --- tema ---
    qt6Packages.qt6ct
    papirus-icon-theme    # //@ pragma IconTheme Papirus-Dark
    morewaita-icon-theme
    adwaita-icon-theme
    bibata-cursors
  ]);
}

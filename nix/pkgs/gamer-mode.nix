# ============================================================================
# gamer-mode — liga e desliga o modo gamer.
#
# O que ele faz que o Quickshell sozinho não faz: matar os daemons que rodam
# FORA do shell (o awww-daemon segura um layer de 3440x1440 e é ele, mais as
# superfícies do shell, que impedem o direct scanout), apagar os enfeites do
# Hyprland e desligar o segundo monitor.
#
# Os três verbos:
#   on     idempotente; liga o estado, mata o que é externo, apaga o Hyprland
#          e reinicia o shell JÁ em modo gamer — singleton QML não morre, então
#          o jeito de um serviço custar zero é não nascer.
#   off    idempotente; `hyprctl reload` devolve tudo (inclusive o monitor),
#          religa os daemons e, se o shell não responder ao IPC, reinicia ele.
#   kill   killswitch. Não fala com o shell nem com o IPC: mata, limpa e sobe
#          do zero. É o que está no SUPER+CTRL+ESC, pra funcionar com o jogo
#          segurando o teclado.
# ============================================================================
{ pkgs, quickshell, repo, monitorPrincipal }:

pkgs.writeShellApplication {
  name = "gamer-mode";

  runtimeInputs = with pkgs; [
    quickshell          # qs ipc
    hyprland            # hyprctl
    procps              # pkill, pgrep
    coreutils
    findutils
    gawk
    gnugrep
    util-linux          # setsid
  ];

  text = ''
    estado="''${XDG_RUNTIME_DIR:-/tmp}/gamer-mode"
    scripts="''${BN_SCRIPTS:-${repo}/scripts}"

    # A instância do Hyprland. O gamemoded e o systemd não herdam a variável,
    # e sem ela o hyprctl fala com instância nenhuma.
    if [ -z "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
      runtime_hypr="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hypr"
      if [ -d "$runtime_hypr" ]; then
        # find e não ls: o shellcheck do writeShellApplication recusa `ls`
        # em substituição de comando (SC2012).
        HYPRLAND_INSTANCE_SIGNATURE="$(find "$runtime_hypr" -mindepth 1 -maxdepth 1 -printf '%T@ %f\n' 2>/dev/null | sort -nr | head -n1 | cut -d' ' -f2-)"
        export HYPRLAND_INSTANCE_SIGNATURE
      fi
    fi

    log() { printf 'gamer-mode: %s\n' "$1" >&2; }

    # O IPC pode estar morto (shell travado, ou nem ter subido). Nunca deixar
    # o script inteiro parar por causa disso: quem garante o estado é o
    # arquivo, não o shell.
    qs_ipc() {
      timeout 2 qs ipc call "$@" >/dev/null 2>&1 || return 1
    }

    hypr() {
      hyprctl eval "$1" >/dev/null 2>&1 || log "hyprctl eval falhou: $1"
    }

    # Em config Lua o `hyprctl keyword` é recusado ("keyword can't work with
    # non-legacy parsers. Use eval."), então tudo passa por hl.config.
    hypr_gamer_look() {
      hypr 'hl.config({
        animations = { enabled = false },
        decoration = {
          rounding = 0,
          dim_inactive = false,
          blur = { enabled = false },
          shadow = { enabled = false },
        },
        general = {
          gaps_in = 0,
          gaps_out = 0,
          border_size = 1,
        },
        misc = {
          background_color = "rgb(000000)",
          disable_hyprland_logo = true,
          disable_splash_rendering = true,
        },
        input = { follow_mouse = 0 },
      })'
    }

    # Desliga todo monitor que não seja o principal, que é fixo (vem do
    # rice-sistema.nix, mesma decisão do hypr/.../utils/monitores.lua).
    #
    # Era "o monitor focado no momento de ligar", e isso erra feio quando o
    # mouse está na outra tela: desligava justamente a que você está olhando.
    # O GAMER_MAIN_MONITOR continua existindo pra sobrepor na mão.
    monitores_secundarios() {
      local principal
      principal="''${GAMER_MAIN_MONITOR:-${monitorPrincipal}}"
      [ -n "$principal" ] || return 0

      # Se o principal não estiver conectado (cabo trocado, monitor na
      # tomada errada), não desliga nada: "todos menos um que não existe"
      # apagaria a tela inteira, e aí nem o botão de sair sobra.
      if ! hyprctl monitors | awk '/^Monitor /{print $2}' | grep -qx "$principal"; then
        log "monitor principal ($principal) não está conectado; não desligo nenhum"
        return 0
      fi

      hyprctl monitors | awk -v p="$principal" '/^Monitor /{ if ($2 != p) print $2 }'
    }

    externos_matar() {
      pkill -f awww-daemon          || true
      pkill -f wallwatch            || true
      pkill -f 'inotifywait -m -e modify' || true
      pkill -f udiskie              || true
      pkill -f 'wl-paste --type'    || true
    }

    # Do mesmo jeito que o hypr/hyprland/lua/autostart.lua sobe.
    externos_subir() {
      pgrep -f awww-daemon >/dev/null || (setsid awww-daemon >/dev/null 2>&1 &)
      pgrep -f wallwatch   >/dev/null || (setsid "$scripts/wallwatch" >/dev/null 2>&1 &)
      pgrep -f udiskie     >/dev/null || (setsid udiskie >/dev/null 2>&1 &)
      pgrep -f 'inotifywait -m -e modify' >/dev/null || \
        (setsid sh -c "inotifywait -m -e modify \"$HOME/.config/hypr/hyprland/json\" --include '.*\.json$' | while read -r _; do hyprctl reload; done" >/dev/null 2>&1 &)
      pgrep -f 'wl-paste --type text' >/dev/null || \
        (setsid wl-paste --type text --watch sh -c 'bnclip store && qs ipc call clipboard reload' >/dev/null 2>&1 &)
      pgrep -f 'wl-paste --type image' >/dev/null || \
        (setsid wl-paste --type image --watch sh -c 'bnclip store && qs ipc call clipboard reload' >/dev/null 2>&1 &)
    }

    # Espera o shell morrer de verdade antes de subir outro. Sem isto o
    # `qs kill` volta antes do processo sair, e quem sobe em seguida acha que
    # já tem shell no ar — o modo ficava sem shell nenhum, e sem o botão de
    # sair dele. Medido: o kill leva mais de 1s.
    esperar_shell_morrer() {
      local i=0
      while pgrep -f 'bin/quickshell' >/dev/null 2>&1 && [ "$i" -lt 25 ]; do
        sleep 0.2
        i=$((i + 1))
      done
    }

    shell_subir() {
      (setsid "$scripts/qs-nothp" >/dev/null 2>&1 &)

      # Confere que subiu mesmo. Entre matar e subir já houve corrida de sobra
      # pra sessão ficar sem shell nenhum — e sem shell não há botão pra sair
      # do modo gamer, o que transforma um toggle num problema.
      local i=0
      while [ "$i" -lt 30 ]; do
        if pgrep -f 'bin/quickshell' >/dev/null 2>&1; then
          return 0
        fi
        sleep 0.2
        i=$((i + 1))
      done

      log "shell não subiu em 6s, tentando de novo"
      (setsid "$scripts/qs-nothp" >/dev/null 2>&1 &)
    }

    shell_reiniciar() {
      qs kill >/dev/null 2>&1 || pkill -f 'bin/quickshell' >/dev/null 2>&1 || true
      esperar_shell_morrer
      shell_subir
    }

    ligar() {
      # IPC primeiro, arquivo depois. A ordem importa: o arquivo é observado
      # pelo shell, então escrevê-lo já dispara a troca — e aí ele passa
      # alguns segundos ocupado descarregando superfície e não responderia ao
      # IPC a tempo. O arquivo fica como garantia pros dois casos em que o
      # IPC não serve: shell travado, e o shell novo que vai subir no lugar
      # deste precisando saber que nasceu em modo gamer.
      qs_ipc gamermode on || log "shell não respondeu ao IPC (seguindo pelo arquivo)"
      printf 'on' > "$estado"

      externos_matar
      hypr_gamer_look

      local m
      while read -r m; do
        [ -n "$m" ] || continue
        log "desligando monitor $m"
        hypr "hl.monitor({ output = \"$m\", disabled = true })"
      done < <(monitores_secundarios)

      # Frio: com as superfícies descarregadas os serviços ainda estariam na
      # RAM. Reiniciando, nenhum chega a ser instanciado.
      shell_reiniciar
      log "ligado"
    }

    desligar() {
      # Mede a vida do shell ANTES de mexer no estado. Depois da troca ele
      # fica ocupado remontando as sete superfícies e não responde a tempo —
      # medido: todo `off` reiniciava o shell à toa por causa disso.
      local shell_vivo=1
      qs_ipc gamermode status || shell_vivo=0

      printf 'off' > "$estado"
      qs_ipc gamermode off || true

      # O reload devolve tudo que o hypr_gamer_look mexeu e os monitores, sem
      # precisar desfazer campo por campo.
      hyprctl reload >/dev/null 2>&1 || log "hyprctl reload falhou"

      if [ "$shell_vivo" -eq 0 ]; then
        log "shell não respondeu ao IPC, reiniciando"
        shell_reiniciar
      fi

      externos_subir
      log "desligado"
    }

    matar() {
      # Killswitch: não depende do shell nem do IPC, e primeiro tira do
      # caminho qualquer instância travada do próprio script.
      pgrep -f 'bin/gamer-mode' | grep -v -e "^$$\$" -e "^$PPID\$" | xargs -r kill -9 2>/dev/null || true

      pkill -9 -f 'bin/quickshell' >/dev/null 2>&1 || true
      rm -f "$estado"
      hyprctl reload >/dev/null 2>&1 || true
      esperar_shell_morrer
      shell_subir
      externos_subir
      log "killswitch: shell e daemons de volta"
    }

    case "''${1:-}" in
      on)     ligar ;;
      off)    desligar ;;
      toggle) if [ "$(cat "$estado" 2>/dev/null)" = "on" ]; then desligar; else ligar; fi ;;
      kill)   matar ;;
      status) cat "$estado" 2>/dev/null || echo off ;;
      *)
        echo "uso: gamer-mode on|off|toggle|kill|status" >&2
        exit 1
        ;;
    esac
  '';
}

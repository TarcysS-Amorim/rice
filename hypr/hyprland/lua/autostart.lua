-- ========================================
--               AUTOSTART
-- ========================================
-- Portado do upstream. O que saiu e por quê:
--
--   /usr/lib/xdg-desktop-portal, /usr/lib/gsd-rfkill
--       caminhos do Arch. No NixOS o programs.hyprland + xdg.portal já sobem
--       os portais; o gsd-rfkill era só pelo botão de rádio do GNOME.
--   kdeconnect-indicator, geary, tmux set-environment, todoist daemon
--       apps que o autor usa e não estão instalados aqui.
--   $BN_SCRIPTS/launch-geoclue
--       decisão D9: o clima passa a usar coordenadas fixas, sem geoclue.
--   $BN_SCRIPTS/xdg-desktop-portal-wallpaper-hypr
--       gambiarra pro portal de wallpaper do Arch; o awww cuida disso aqui.

hl.on("hyprland.start", function()
	-- Agente de polkit. Não vem do upstream: lá quem atende o polkit é o
	-- próprio Quickshell (surfaces/polkit), que entra na Fase 5. Até lá fica o
	-- hyprpolkitagent, que já era o desta máquina — sem ele o virt-manager e
	-- os prompts de senha gráficos falham calados.
	hl.exec_cmd("systemctl --user start hyprpolkitagent")

	-- Daemon do wallpaper (awww, ex-swww).
	hl.exec_cmd("awww-daemon")

	-- Montagem automática de mídia removível (precisa do services.udisks2).
	hl.exec_cmd("udiskie")

	-- Pré-carrega as taxas de câmbio pra página calculadora não travar no
	-- primeiro uso.
	hl.exec_cmd("qalc -exrates 1+1")

	hl.exec_cmd("gsettings set org.gnome.desktop.wm.preferences button-layout :close")

	-- Histórico de área de transferência. O `qs ipc call` só tem efeito depois
	-- da Fase 3; sem o shell no ar o bnclip ainda guarda normalmente.
	hl.exec_cmd("wl-paste --type text --watch sh -c 'bnclip store && qs ipc call clipboard reload'")
	hl.exec_cmd("wl-paste --type image --watch sh -c 'bnclip store && qs ipc call clipboard reload'")

	-- O Quickshell grava os JSONs em hyprland/json/ e este laço recarrega a
	-- config quando eles mudam. É o que faz SUPER+G, SUPER+X e o modo
	-- powersaver terem efeito imediato.
	hl.exec_cmd("inotifywait -m -e modify $HOME/.config/hypr/hyprland/json --include '.*\\.json$' | while read -r _; do hyprctl reload; done")

	-- O shell. O qs-nothp desliga Transparent Huge Pages só pra este processo,
	-- que é o que mais economiza RAM num programa com muitas threads.
	hl.exec_cmd("$BN_SCRIPTS/qs-nothp")

	-- Vigia ~/Pictures/Wallpapers e mantém as miniaturas e o wallpapers.json
	-- que a página de wallpaper do launcher lê.
	hl.exec_cmd("$BN_SCRIPTS/wallwatch")

	hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme 'bn-adw'")

	-- Servidor VNC do acesso remoto (ver /etc/nixos/remoto.nix). Vive aqui, e
	-- não num systemd user service, porque precisa do WAYLAND_DISPLAY desta
	-- sessão — subindo pelo compositor ele já nasce com o ambiente certo.
	--
	-- Amarrado ao 127.0.0.1 de propósito: quem chega de fora entra por túnel
	-- SSH (ssh -L 5900:127.0.0.1:5900), então a 5900 nunca sai da loopback,
	-- nem pra LAN, nem pra dentro da própria Tailscale.
	hl.exec_cmd("wayvnc 127.0.0.1 5900")

	-- ---- entra na Fase 6 (inatividade) ----
	-- hl.exec_cmd("hypridle")
end)

hl.on("hyprland.shutdown", function()
	hl.exec_cmd("pkill -f wallwatch")
	hl.exec_cmd("pkill -f inotifywait")
	hl.exec_cmd("pkill -x wayvnc")
end)

-- ========================================
--              KEYBINDINGS
-- ========================================
-- Portado do upstream. Os atalhos que chamam `qs ipc call` ou
-- hl.dsp.global("quickshell:...") só fazem efeito a partir da Fase 3, quando o
-- Quickshell entra; até lá não dão erro, apenas não fazem nada.
--
-- Mudanças em relação ao original (todas marcadas no corpo com "ADAPTADO"):
--   SUPER + SHIFT + RETURN   saiu: era `ghostty -e $BN_SCRIPTS/tmux-main`, e
--                            nem o ghostty nem o tmux entram neste port
--   SUPER + CONTROL + SHIFT + Q   novo: sair do Hyprland. O upstream não tem
--                            atalho de saída porque usa o menu de energia do
--                            Quickshell, que só chega na Fase 5
--   SUPER + CONTROL + Q      novo: fechamento forçado, para apps que ignoram o
--                            close educado do SUPER + Q (TradingView Flatpak)
--   SUPER + ALT + M          novo: mangohud-toggle, que nesta máquina estava em
--                            SUPER + SHIFT + M — ocupado aqui pelo scratchpad
--   SUPER + SHIFT + T        comentado: o tradutor está fora do escopo do port
--   SUPER + setas            novo: foco direcional, espelhando SUPER + ALT + HJKL
--   SUPER + roda do mouse    novo: anda pelos workspaces (wk:go next/previous)

local json = require("hyprland.lua.utils.json")
local wk = require("hyprland.lua.utils.workspaces")

local workspaces = {
	["1"] = 1,
	["2"] = 2,
	["3"] = 3,
	["4"] = 4,
	["5"] = 5,
	["6"] = 6,
	["7"] = 7,
	["8"] = 8,
	["9"] = 9,
	["0"] = "last",
	["L"] = "next",
	["H"] = "previous",
	["MINUS"] = "new",
	["GRAVE"] = "back",
}

hl.bind("SUPER + RETURN", hl.dsp.exec_cmd("kitty"), { description = "Launch terminal", repeating = true })
hl.bind("SUPER + CONTROL + RETURN", hl.dsp.exec_cmd("kitty", { float = true }), { description = "Launch floating terminal" })
-- ADAPTADO: o SUPER + SHIFT + RETURN do upstream abria o ghostty com uma sessão
-- tmux. Nenhum dos dois entra neste port, então o atalho fica livre.

hl.bind("SUPER + SPACE", hl.dsp.global("quickshell:launcher-toggle"), { description = "Toggle launcher" })
hl.bind("SUPER + E", hl.dsp.exec_cmd("nautilus --new-window"), { description = "Open file manager" })
hl.bind("SUPER + SHIFT + E", hl.dsp.global("quickshell:launcher-files"), { description = "Browse files" })
hl.bind("SUPER + V", hl.dsp.global("quickshell:launcher-clipboard"), { description = "Open clipboard manager" })
hl.bind("SUPER + K", hl.dsp.global("quickshell:launcher-keybinds"), { description = "Show keybindings" })
hl.bind("SUPER + N", hl.dsp.global("quickshell:launcher-tasks"), { description = "Open Todos" })
hl.bind("SUPER + D", hl.dsp.global("quickshell:launcher-monitors"), { description = "Open display settings" })
hl.bind("SUPER + C", hl.dsp.exec_cmd("qs ipc call colorpicker hex"), { description = "Pick color" })
hl.bind("SUPER + B", hl.dsp.exec_cmd("qs ipc call settings toggle hideTopBar"), { description = "Toggle bar visibility" })
hl.bind("SUPER + W", hl.dsp.global("quickshell:wallpaper-selector"), { description = "Select wallpaper" })
-- A pagina de wallpapers do launcher continua acessivel por dentro do launcher.
hl.bind("SUPER + U", hl.dsp.global("quickshell:launcher-unsplash"), { description = "Unsplash" })
hl.bind("SUPER + A", hl.dsp.global("quickshell:launcher-wallhaven"), { description = "Wallhaven" })
hl.bind("SUPER + CONTROL + W", hl.dsp.exec_cmd("$BN_SCRIPTS/select-wallpaper --random"), { description = "Random wallpaper" })
hl.bind("SUPER + CONTROL + R", hl.dsp.exec_cmd("$BN_SCRIPTS/qs-nothp kill; $BN_SCRIPTS/qs-nothp"), { description = "Restart Quickshell" })

-- ---- MODO GAMER ----
-- O toggle é um bind comum: pra ligar o modo você ainda está fora do jogo.
hl.bind("SUPER + F12", hl.dsp.exec_cmd("gamer-mode toggle"), { description = "Toggle gamer mode" })

-- O killswitch precisa do `dont_inhibit` (o `bindp` do hyprlang): com o jogo
-- segurando o teclado pelo protocolo de inibição de atalhos, um bind normal
-- nunca chega ao compositor — e é justamente aí que se precisa deste.
hl.bind("SUPER + CONTROL + ESCAPE", hl.dsp.exec_cmd("gamer-mode kill"), {
	description = "Gamer mode killswitch",
	dont_inhibit = true,
	locked = true,
})
hl.bind("SUPER + SHIFT + R", hl.dsp.global("quickshell:bar-resources"), { description = "Toggle bar resources module" })
hl.bind("SUPER + SHIFT + P", hl.dsp.global("quickshell:bar-mpris"), { description = "Toggle bar media module" })
hl.bind("SUPER + SHIFT + D", hl.dsp.global("quickshell:bar-datetime"), { description = "Toggle bar date/time module" })
hl.bind("SUPER + SHIFT + W", hl.dsp.global("quickshell:bar-weather"), { description = "Toggle bar weather module" })
hl.bind("SUPER + SHIFT + C", hl.dsp.global("quickshell:bar-controlcenter"), { description = "Toggle bar corner menu" })
hl.bind("SUPER + SHIFT + B", hl.dsp.global("quickshell:bar-battery"), { description = "Toggle bar battery module" })
-- ADAPTADO: o tradutor do upstream roda um LibreTranslate em venv, fora do
-- escopo deste port.
-- hl.bind("SUPER + SHIFT + T", hl.dsp.global("quickshell:launcher-translate"), { description = "Translate" })
hl.bind("SUPER + SHIFT + Q", hl.dsp.global("quickshell:launcher-processes"), { description = "Kill process selector" })
hl.bind("SUPER + PERIOD", hl.dsp.global("quickshell:launcher-emojis"), { description = "Emoji picker" })
hl.bind("XF86Calculator", hl.dsp.global("quickshell:launcher-calculator"), { repeating = true })

hl.bind("SUPER + S", hl.dsp.layout("swapsplit"), { description = "Swap split" })
hl.bind("SUPER + Y", hl.dsp.layout("togglesplit"), { description = "Toggle window split" })
hl.bind("SUPER + Q", hl.dsp.window.close(), { description = "Close window", repeating = true })
-- ADAPTADO: fechamento forçado. Apps Electron empacotados em Flatpak (o
-- TradingView é o caso aqui) ignoram o xdg_toplevel.close que o SUPER + Q
-- envia, então a janela nunca sai. Este atalho pede o fechamento educado e,
-- se em 2s o processo ainda estiver de pé, manda SIGTERM e depois SIGKILL.
hl.bind("SUPER + CONTROL + Q", function()
	local w = hl.get_active_window()
	if w == nil then
		return
	end
	hl.dispatch(hl.dsp.window.close())
	hl.dispatch(hl.dsp.exec_cmd(
		"sh -c 'sleep 2; kill -0 " .. w.pid .. " 2>/dev/null || exit 0; " ..
		"kill -TERM " .. w.pid .. "; sleep 3; kill -KILL " .. w.pid .. " 2>/dev/null'"
	))
end, { description = "Force close window" })
hl.bind("SUPER + T", function()
	hl.dispatch(hl.dsp.window.float())
	local active_window = hl.get_active_window()
	if active_window and active_window.floating and active_window.initial_class ~= "Emulator" then
		hl.dispatch(hl.dsp.window.resize({ x = 1326, y = 747, relative = false }))
	end
	hl.dispatch(hl.dsp.window.center())
end, { description = "Toggle floating" })
hl.bind("SUPER + EQUAL", hl.dsp.window.center(), { description = "Center window" })
hl.bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }), { description = "Toggle maximized" })
hl.bind("SUPER + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { description = "Toggle fullscreen" })
hl.bind("SUPER + X", function()
	local powersaver_json = json.load("powersaver.json")
	if powersaver_json.enabled then
		return
	end
	local windowrules = json.load("rules.json").windowrules
	windowrules.xray = not windowrules.xray
	json.set("rules.json", "windowrules", windowrules)
end, { description = "Toggle windows x-ray mode" })
hl.bind("SUPER + SHIFT + X", function()
	local powersaver_json = json.load("powersaver.json")
	if powersaver_json.enabled then
		return
	end
	hl.dispatch(hl.dsp.exec_cmd([[ sh -c '[ "$(qs ipc call settings get transparentize)" = "true" ] && qs ipc call settings set transparentize false || qs ipc call settings set transparentize true' ]]))
end, { description = "Toggle layer x-ray mode" })

hl.bind("SUPER + CONTROL + P", function()
	local w = hl.get_active_window()
	local mon = hl.get_active_monitor()
	if w == nil or mon == nil then
		return
	end
	local pip = not w.pinned
	local border = pip and 0 or "unset"
	local rounding = pip and (hl.get_config("decoration.rounding") - 6) or "unset"
	if pip and not w.floating then
		hl.dispatch(hl.dsp.window.float({ action = "set" }))
	end
	if not pip then
		hl.dispatch(hl.dsp.window.float({ action = "unset" }))
	end
	hl.dispatch(hl.dsp.window.pin({ action = pip and "set" or "unset" }))
	hl.dispatch(hl.dsp.window.set_prop({ prop = "border_size", value = border }))
	hl.dispatch(hl.dsp.window.set_prop({ prop = "rounding", value = rounding }))
	if pip then
		local pip_w = 581
		local pip_h = pip_w / 16 * 9
		hl.dispatch(hl.dsp.window.resize({ x = pip_w - w.size.x, y = pip_h - w.size.y, relative = true }))
		hl.dispatch(hl.dsp.window.move({ x = mon.position.x + mon.size.width - pip_w - 16, y = mon.position.y + 46, relative = false }))
	end
	hl.dispatch(hl.dsp.exec_cmd("qs ipc call popup showInfo 'Picture-in-Picture " .. (pip and "On" or "Off") .. "' '' 3000"))
end, { description = "Toggle Picture-in-Picture mode" })

-- Move
hl.bind("SUPER + CONTROL + H", hl.dsp.window.move({ direction = "left" }), { description = "Move window left", repeating = true })
hl.bind("SUPER + CONTROL + J", hl.dsp.window.move({ direction = "down" }), { description = "Move window down", repeating = true })
hl.bind("SUPER + CONTROL + K", hl.dsp.window.move({ direction = "up" }), { description = "Move window up", repeating = true })
hl.bind("SUPER + CONTROL + L", hl.dsp.window.move({ direction = "right" }), { description = "Move window right", repeating = true })

-- Focus
hl.bind("SUPER + ALT + H", hl.dsp.focus({ direction = "left" }), { description = "Focus window left", repeating = true })
hl.bind("SUPER + ALT + J", hl.dsp.focus({ direction = "down" }), { description = "Focus window down", repeating = true })
hl.bind("SUPER + ALT + K", hl.dsp.focus({ direction = "up" }), { description = "Focus window up", repeating = true })
hl.bind("SUPER + ALT + L", hl.dsp.focus({ direction = "right" }), { description = "Focus window right", repeating = true })

-- ADAPTADO: as setas fazem o mesmo foco direcional do SUPER + ALT + HJKL acima.
-- O upstream só tem a versão vim; o SUPER + seta não estava preso a nada.
hl.bind("SUPER + left", hl.dsp.focus({ direction = "left" }), { description = "Focus window left", repeating = true })
hl.bind("SUPER + down", hl.dsp.focus({ direction = "down" }), { description = "Focus window down", repeating = true })
hl.bind("SUPER + up", hl.dsp.focus({ direction = "up" }), { description = "Focus window up", repeating = true })
hl.bind("SUPER + right", hl.dsp.focus({ direction = "right" }), { description = "Focus window right", repeating = true })

-- Resize
hl.bind("SUPER + SHIFT + ALT + H", hl.dsp.window.resize({ x = -20, y = 0, relative = true }), { description = "Resize window left", repeating = true })
hl.bind("SUPER + SHIFT + ALT + J", hl.dsp.window.resize({ x = 0, y = 20, relative = true }), { description = "Resize window down", repeating = true })
hl.bind("SUPER + SHIFT + ALT + K", hl.dsp.window.resize({ x = 0, y = -20, relative = true }), { description = "Resize window up", repeating = true })
hl.bind("SUPER + SHIFT + ALT + L", hl.dsp.window.resize({ x = 20, y = 0, relative = true }), { description = "Resize window right", repeating = true })

for key, ws in pairs(workspaces) do
	hl.bind("SUPER + " .. key, wk:go(ws), { description = "Go to workspace " .. ws, repeating = true })
end
for key, ws in pairs(workspaces) do
	hl.bind("SUPER + SHIFT + " .. key, wk:move(ws, true), { description = "Move to workspace " .. ws, repeating = true })
end
for key, ws in pairs(workspaces) do
	hl.bind("SUPER + CONTROL + SHIFT + " .. key, wk:move(ws, false), { description = "Move silently to workspace " .. ws, repeating = true })
end

-- ADAPTADO: SUPER + roda do mouse anda pelos workspaces. Usa o mesmo wk:go do
-- SUPER + L / SUPER + H, que caminha pelos 9 slots do monitor e sincroniza o
-- outro monitor; o `focus({ workspace = "e+1" })` do exemplo da upstream
-- andaria por id global e furaria os slots fixos do workspacerules.lua.
-- Direção invertida a pedido: roda pra baixo volta, roda pra cima avança
-- (combina com o natural_scroll = true do input.lua).
hl.bind("SUPER + mouse_down", wk:go("previous"), { description = "Previous workspace (scroll)" })
hl.bind("SUPER + mouse_up", wk:go("next"), { description = "Next workspace (scroll)" })

hl.bind("SUPER + M", hl.dsp.workspace.toggle_special("magic"), { description = "Toggle scratchpad" })
hl.bind("SUPER + SHIFT + M", hl.dsp.window.move({ workspace = "special:magic", follow = true }), { description = "Move to scratchpad (follow)" })
hl.bind("SUPER + CONTROL + SHIFT + M", hl.dsp.window.move({ workspace = "special:magic", follow = false }), { description = "Move to scratchpad silently" })

hl.bind("SUPER + CONTROL + B", function()
	local powersaver_json = json.load("powersaver.json")
	if powersaver_json.enabled then
		return
	end
	local blur = json.load("decoration.json").blur
	blur.enabled = not blur.enabled
	json.set("decoration.json", "blur", blur)
end, { description = "Toggle blur" })

hl.bind("SUPER + G", function()
	local general = json.load("general.json")
	general.big_gaps_out = not general.big_gaps_out
	json.set("general.json", nil, general)
end, { description = "Toggle gaps" })

hl.bind("SUPER + CONTROL + SHIFT + O", function()
	hl.dispatch(hl.dsp.dpms({ action = "toggle" }))
	hl.dispatch(hl.dsp.exec_cmd("qs ipc call hyprland setDPMS " .. tostring(hl.get_active_monitor().dpms_status)))
end, { description = "Toggle monitor power" })

hl.bind("SUPER + DELETE", hl.dsp.exec_cmd("loginctl lock-session"), { description = "Lock screen" })

-- ADAPTADO: sair da sessão. O upstream não tem atalho pra isso — lá quem
-- desliga/reinicia/sai é o menu de energia do Quickshell, que chega na Fase 5.
-- Enquanto isso, sem este bind não haveria como encerrar o Hyprland pelo teclado.
hl.bind("SUPER + CONTROL + SHIFT + Q", hl.dsp.exit(), { description = "Exit Hyprland" })

-- ADAPTADO: liga/desliga o MangoHud (wrapper do /etc/nixos/hyprland.nix). Nesta
-- máquina estava em SUPER + SHIFT + M, que aqui é "mover pro scratchpad".
hl.bind("SUPER + ALT + M", hl.dsp.exec_cmd("mangohud-toggle"), { description = "Toggle MangoHud" })
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("qs ipc call screencapture region"), { description = "Screenshot selection" })

hl.bind("SUPER + CONTROL + EQUAL", function()
	local zoom_factor = hl.get_config("cursor.zoom_factor")
	hl.config({ cursor = { zoom_factor = math.floor(zoom_factor * 10 + 0.5 + 1) / 10 } })
end, { description = "Cursor zoom in", repeating = true })

hl.bind("SUPER + CONTROL + MINUS", function()
	local zoom_factor = hl.get_config("cursor.zoom_factor")
	if math.floor(zoom_factor * 10 + 0.5 - 1) >= 10 then
		hl.config({ cursor = { zoom_factor = math.floor(zoom_factor * 10 + 0.5 - 1) / 10 } })
	end
end, { description = "Cursor zoom out", repeating = true })
hl.bind("SUPER + CONTROL + 0", function()
	hl.config({ cursor = { zoom_factor = 1.0 } })
end, { description = "Reset cursor zoom" })

hl.bind("ALT + TAB", hl.dsp.global("quickshell:alttab-next"), { description = "Window switcher next", repeating = true })
hl.bind("ALT + SHIFT + TAB", hl.dsp.global("quickshell:alttab-previous"), { description = "Window switcher previous", repeating = true })

hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("qs ipc call volume increaseVolume 0.05 || wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+ --limit $(awk '{print ($2 >= 1.0) ? 1.5 : 1.0}' <<< $(wpctl get-volume @DEFAULT_AUDIO_SINK@))"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("qs ipc call volume decreaseVolume 0.05 || wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- --limit $(awk '{print ($2 >= 1.0) ? 1.5 : 1.0}' <<< $(wpctl get-volume @DEFAULT_AUDIO_SINK@))"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("qs ipc call volume toggleVolumeMute || wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true, repeating = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("qs ipc call volume toggleMicMute || wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("qs ipc call brightness increment 0.05 || brightnessctl s 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("qs ipc call brightness decrement 0.05 || brightnessctl s 5%-"), { locked = true, repeating = true })

hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

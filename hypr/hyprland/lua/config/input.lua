-- ========================================
--                  INPUT
-- ========================================
-- Teclado e mouse são preferência pessoal, não parte do visual do rice, então
-- aqui vale o que já estava no ~/.config/hypr/hyprland.lua desta máquina, não
-- o do upstream. Diferenças em relação ao original:
--
--   kb_layout "us" + kb_variant "altgr-intl" -> "br" (ABNT2, confirmado por
--     `hyprctl devices`: todos os teclados sobem com keymap "Portuguese (Brazil)")
--   kb_options "caps:escape"                 -> fora (não estava em uso aqui)
--   accel_profile "adaptive" + sensitivity   -> "flat", sem aceleração
--   repeat_rate 50 / repeat_delay 250        -> 40 / 400

hl.config({
	input = {
		kb_layout = "br",
		follow_mouse = true,
		repeat_rate = 40,
		repeat_delay = 400,
		accel_profile = "flat",

		-- Sem touchpad nesta máquina; fica só por simetria com o upstream.
		touchpad = {
			natural_scroll = true,
			disable_while_typing = true,
		},
	},
})

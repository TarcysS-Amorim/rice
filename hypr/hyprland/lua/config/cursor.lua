-- ========================================
--                CURSOR
-- ========================================

hl.config({
	cursor = {
		inactive_timeout = 5,
		hide_on_key_press = false,
		min_refresh_rate = 60,
		-- CORRIGIDO: era 1 (força cursor por software), herdado do upstream, que
		-- é um contorno de NVIDIA. Esta máquina é amdgpu: com cursor por software
		-- a AOC — que só tem o wallpaper, sem barra nem janelas — nunca redesenha,
		-- e o último cursor desenhado nela ficava congelado na tela. 0 = usa o
		-- plano de cursor do hardware, que funciona inclusive com transform 1.
		no_hardware_cursors = 0,
		zoom_rigid = false,
		zoom_detached_camera = true,
		zoom_disable_aa = true,
		zoom_factor = 1.0,
	},
})

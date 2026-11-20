-- ========================================
--                  MISC
-- ========================================

hl.config({
	misc = {
		force_default_wallpaper = false,
		disable_hyprland_logo = true,
		disable_splash_rendering = true,
		enable_anr_dialog = false,
		focus_on_activate = true,
		close_special_on_empty = true,
		on_focus_under_fullscreen = true,
		render_unfocused_fps = 1,
		session_lock_xray = true,

		-- Rede de segurança pra Fase 6: se o LockService do Quickshell morrer com a
		-- tela travada, o Hyprland deixa o processo de bloqueio ser recriado em vez
		-- de prender a sessão.
		allow_session_lock_restore = true,
	},
})

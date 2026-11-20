-- ========================================
--                  BINDS
-- ========================================

hl.config({
	binds = {
		scroll_event_delay = 0,
		hide_special_on_workspace_change = false,
		-- drag_center_window não existe no Hyprland 0.55.4 (só no git). Conferido
		-- em /run/current-system/sw/share/hypr/stubs/hl.meta.lua.
		-- drag_center_window = false,
	},
})

-- ========================================
--                  BINDS
-- ========================================

hl.config({
	binds = {
		-- ADAPTADO: era 0 (valor do upstream, que não tem bind nenhum na roda do
		-- mouse). Com SUPER + roda trocando de workspace, 0 deixa cada evento de
		-- alta resolução da roda virar uma troca, e um clique do detent vira
		-- várias. 300 é o padrão do próprio Hyprland: segura um disparo por vez,
		-- então uma linha da roda = um workspace. Só afeta bind de scroll, não o
		-- scroll dentro dos aplicativos.
		scroll_event_delay = 300,
		hide_special_on_workspace_change = false,
		-- drag_center_window não existe no Hyprland 0.55.4 (só no git). Conferido
		-- em /run/current-system/sw/share/hypr/stubs/hl.meta.lua.
		-- drag_center_window = false,
	},
})

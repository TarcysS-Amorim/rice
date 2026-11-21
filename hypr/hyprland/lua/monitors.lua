-- ========================================
--               MONITORS
-- ========================================
-- No upstream este arquivo só lê o monitors.json que o MonitorService do
-- Quickshell grava — a página "monitores" do launcher é quem configura tudo.
--
-- Adaptação: a resolução da lista (json ou padrão desta máquina) foi para
-- `utils/monitores.lua`, porque o workspacerules.lua precisa dela também.

local monitores = require("hyprland.lua.utils.monitores")

for _, monitor in ipairs(monitores.lista()) do
	hl.monitor(monitor)
end

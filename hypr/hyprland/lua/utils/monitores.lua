-- ========================================
--         LISTA DE MONITORES (shared)
-- ========================================
-- `monitors.lua` e `rules/workspacerules.lua` precisam da mesma lista: um
-- aplica `hl.monitor`, o outro gera os workspaces persistentes de cada
-- monitor. Resolver em dois lugares daria para os dois discordarem quando o
-- MonitorService do Quickshell reescrever o monitors.json, então a resolução
-- mora aqui.

local json = require("hyprland.lua.utils.json")

-- AOC 24G4 à esquerda, na vertical. transform 1 = 90°, então a largura
-- lógica vira 1080 — que é de onde sai o x = 1080 da Samsung.
-- Samsung S34CG50 ultrawide à direita; é o monitor principal (decisão D8).
local padrao = {
	{
		output = "DP-1",
		mode = "1920x1080@120.003",
		position = "0x0",
		scale = 1,
		transform = 1,
	},
	{
		output = "HDMI-A-1",
		mode = "3440x1440@100",
		position = "1080x0",
		scale = 1,
	},
}

local M = {}

-- Enquanto o monitors.json não existir (primeira execução, ou antes da Fase 4),
-- cai no padrão com os monitores reais desta máquina. Sem isso o Hyprland
-- subiria em modo automático e a AOC perderia a rotação.
function M.lista()
	local monitors_json = json.load("monitors.json")
	if type(monitors_json) == "table" and #monitors_json > 0 then
		return monitors_json
	end
	return padrao
end

M.padrao = padrao

return M

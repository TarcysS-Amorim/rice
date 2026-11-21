-- ========================================
--             WORKSPACERULES
-- ========================================

local monitores = require("hyprland.lua.utils.monitores")

-- Maximized
hl.workspace_rule({
	workspace = "f[1]",
	gaps_out = 0,
})

-- 9 workspaces persistentes por monitor.
--
-- Por que persistentes: o módulo Workspaces.qml da barra mostra sempre 9
-- pílulas, numeradas pela POSIÇÃO do workspace dentro do monitor focado
-- (`groupStart + index + 1`), e preenche o que falta com placeholders apagados
-- e sem clique. E o keybindings.lua trata SUPER+N como "o N-ésimo workspace
-- deste monitor". Com workspaces dinâmicos os dois desandam: o Hyprland destrói
-- todo workspace vazio que perde o foco, então o slot N nunca existe até os
-- N-1 anteriores existirem, e SUPER+5 acabava caindo no slot 2. Fixando os 9,
-- a posição de cada um é estável e SUPER+N sempre bate com a pílula N.
--
-- O upstream não precisa disso porque usa o seletor "m~N" do Hyprland, que
-- resolve o slot por monitor sozinho. Esse seletor não existe na 0.55.4.
--
-- Os ids são um bloco de 10 por monitor, na ordem da lista de monitores:
-- o 1º monitor fica com 1..9, o 2º com 11..19, e assim por diante. Os ids em
-- si não aparecem em lugar nenhum da interface — a barra numera por posição —,
-- o bloco existe só para cada monitor ter uma faixa própria que não colide.
local WORKSPACES_POR_MONITOR = 9
local BLOCO = 10

for indice, monitor in ipairs(monitores.lista()) do
	local saida = monitor.output or monitor.name
	if saida then
		for slot = 1, WORKSPACES_POR_MONITOR do
			hl.workspace_rule({
				workspace = tostring((indice - 1) * BLOCO + slot),
				monitor = saida,
				persistent = true,
			})
		end
	end
end

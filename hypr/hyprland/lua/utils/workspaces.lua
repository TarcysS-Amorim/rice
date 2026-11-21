local fuzzy = require("hyprland.lua.utils.fuzzy")

local M = {}

-- CORRIGIDO: este módulo usava `ws.addressable_name`
-- e o seletor "m~N". Nenhum dos dois existe no Hyprland 0.55.4, então todo
-- atalho de workspace virava no-op. Agora comparamos por `ws.id` e devolvemos
-- ou o próprio objeto HL.Workspace ou um id numérico — ambos são
-- HL.WorkspaceSelector válidos.

-- Slots de um monitor: os workspaces não-especiais dele, ordenados por id.
-- A posição nesta lista é o número que a barra mostra na pílula.
local function slots_do_monitor(monitor_id)
	local lista = {}
	for _, ws in pairs(hl.get_workspaces()) do
		if ws.id and ws.id >= 1 and not ws.special and ws.monitor and ws.monitor.id == monitor_id then
			table.insert(lista, ws)
		end
	end
	table.sort(lista, function(a, b)
		return a.id < b.id
	end)
	return lista
end

-- Índice do workspace `ws_id` dentro dos slots de `monitor_id`, ou nil
local function indice_do_slot(monitor_id, ws_id)
	for i, ws in ipairs(slots_do_monitor(monitor_id)) do
		if ws.id == ws_id then
			return i
		end
	end
	return nil
end

-- Os monitores andam juntos: todos mostram o mesmo slot. Chamado depois de uma
-- troca de workspace, leva os outros monitores para o slot em que o monitor
-- ativo acabou de cair e devolve o foco para onde estava.
--
-- O Hyprland não tem como trocar o workspace de um monitor que não está focado:
-- `focus({ monitor = X, workspace = Y })` é aceito e ignorado (testado). O
-- jeito que funciona é focar o monitor, trocar o workspace e voltar.
local function sincronizar_monitores()
	local ativo = hl.get_active_monitor()
	local atual = hl.get_active_workspace()
	if not ativo or not atual or atual.special then
		return
	end

	local indice = indice_do_slot(ativo.id, atual.id)
	if not indice then
		return
	end

	local saiu_do_lugar = false
	for _, mon in pairs(hl.get_monitors()) do
		if mon.id ~= ativo.id then
			local alvo = slots_do_monitor(mon.id)[indice]
			local mostrando = mon.active_workspace
			if alvo and (not mostrando or mostrando.id ~= alvo.id) then
				hl.dispatch(hl.dsp.focus({ monitor = mon.name }))
				hl.dispatch(hl.dsp.focus({ workspace = alvo }))
				saiu_do_lugar = true
			end
		end
	end

	if saiu_do_lugar then
		hl.dispatch(hl.dsp.focus({ monitor = ativo.name }))
	end
end

-- Menor id livre >= 1, para materializar um slot que ainda não existe
local function next_free_id()
	local used = {}
	for _, ws in pairs(hl.get_workspaces()) do
		if ws.id and ws.id >= 1 then
			used[ws.id] = true
		end
	end
	local id = 1
	while used[id] do
		id = id + 1
	end
	return id
end

-- Internal helper to calculate the target workspace based on the action argument
-- is_move distinguia, no upstream, quantas janelas sobravam antes de criar um
-- workspace novo. Com os 9 slots persistentes isso não decide mais nada, mas o
-- parâmetro fica porque M:move o passa.
local function get_target_workspace(arg, is_move) -- luacheck: ignore is_move
	local active_monitor = hl.get_active_monitor()
	local active_workspace = hl.get_active_workspace()

	if not active_monitor or not active_workspace then
		return nil
	end

	local workspaces = hl.get_workspaces()
	local monitor_workspaces = {}
	local global_max_id = 0

	-- Filter and gather workspace info
	for _, ws in pairs(workspaces) do
		if ws.id ~= nil and ws.id >= 1 and not ws.special then
			if ws.id > global_max_id then
				global_max_id = ws.id
			end

			if ws.monitor and ws.monitor.id == active_monitor.id then
				table.insert(monitor_workspaces, ws)
			end
		end
	end

	-- Sort workspaces on this monitor by ID
	table.sort(monitor_workspaces, function(a, b)
		return a.id < b.id
	end)

	-- Helper to find the last non-empty workspace on the current monitor
	local function get_last_non_empty()
		for i = #monitor_workspaces, 1, -1 do
			if monitor_workspaces[i].windows > 0 then
				return monitor_workspaces[i]
			end
		end
		return nil
	end

	-- Direct workspace slot: o N-ésimo workspace deste monitor
	if type(arg) == "number" then
		local target_ws = monitor_workspaces[arg]
		if target_ws then
			if target_ws.id == active_workspace.id then
				-- Já estamos neste workspace. O upstream voltava para o anterior
				-- (previous_per_monitor); aqui não faz nada, que é o que o
				-- usuário espera de apertar SUPER+N duas vezes.
				-- A exceção é com um workspace especial aberto: aí o SUPER+N
				-- refoca o workspace normal, fechando o especial.
				if hl.get_active_special_workspace() ~= nil then
					return active_workspace
				end
				return nil
			end
			return target_ws
		end
		-- Com os workspaces persistentes do workspacerules.lua este caso não
		-- deve acontecer para 1..9; fica como rede para um monitor fora da lista.
		return next_free_id()
	end

	local indice_ativo = indice_do_slot(active_monitor.id, active_workspace.id)

	-- next/previous andam pelos slots do monitor e param nas pontas. O upstream
	-- criava um workspace novo ao passar do último usado, porque lá os
	-- workspaces são dinâmicos; aqui os 9 já existem (ver workspacerules.lua),
	-- então andar de slot em slot é o que corresponde às pílulas da barra.
	if arg == "next" then
		if indice_ativo then
			return monitor_workspaces[indice_ativo + 1]
		end
		return "m+1"
	elseif arg == "previous" then
		if indice_ativo then
			return monitor_workspaces[indice_ativo - 1]
		end
		return "m-1"
	elseif arg == "last" then
		local last_non_empty = get_last_non_empty()
		return last_non_empty or nil
	elseif arg == "back" then
		return "previous_per_monitor"
	elseif arg == "new" then
		-- Primeiro slot livre deste monitor; se os 9 estiverem ocupados, abre um
		-- slot extra no fim.
		for _, ws in ipairs(monitor_workspaces) do
			if ws.windows == 0 and ws.id ~= active_workspace.id then
				return ws
			end
		end
		return global_max_id + 1
	end

	return nil
end

-- Focus a workspace
function M:go(arg)
	return function()
		local target = get_target_workspace(arg, false)
		if target then
			hl.dispatch(hl.dsp.focus({ workspace = target }))
			sincronizar_monitores()
		end
	end
end

-- Move active window to a workspace (follow: boolean)
function M:move(arg, follow)
	return function()
		local target = get_target_workspace(arg, true)
		if target then
			hl.dispatch(hl.dsp.window.move({ workspace = target, follow = follow }))
			-- Só sincroniza quando o foco foi junto; num move silencioso você
			-- continua onde estava e os outros monitores não têm que se mexer.
			if follow then
				sincronizar_monitores()
			end
		end
	end
end

-- Move a window to a workspace (follow: boolean)
function M:move_win(win_query, ws_query, follow)
	local w = fuzzy.find(win_query, hl.get_windows(), function(x)
		return x.class .. " " .. x.title
	end)

	return function()
		local ws_target = get_target_workspace(ws_query, true)
		if ws_target then
			hl.dispatch(hl.dsp.window.move({ window = w, workspace = ws_target, follow = follow }))
		end
	end
end

M.get_target_workspace = get_target_workspace
M.sincronizar_monitores = sincronizar_monitores
return M

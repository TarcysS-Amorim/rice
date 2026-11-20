-- ========================================
--               MONITORS
-- ========================================
-- No upstream este arquivo só lê o monitors.json que o MonitorService do
-- Quickshell grava — a página "monitores" do launcher é quem configura tudo.
--
-- Adaptação: enquanto esse JSON não existir (primeira execução, ou antes da
-- Fase 4), caímos num padrão com os monitores reais desta máquina. Sem isso o
-- Hyprland subiria em modo automático e a AOC perderia a rotação.

local json = require("hyprland.lua.utils.json")
local monitors_json = json.load("monitors.json")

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

if type(monitors_json) == "table" and #monitors_json > 0 then
    for _, monitor in ipairs(monitors_json) do
        hl.monitor(monitor)
    end
else
    for _, monitor in ipairs(padrao) do
        hl.monitor(monitor)
    end
end

-- bnchroma.nvim — tinge o tokyonight com a paleta que o bnchroma tira do wallpaper.
--
-- Por que tingir em vez de gerar um tema do zero: o bnchroma entrega um degradê
-- de UM tom só (16 passos de luminosidade da cor de origem). Um tema feito só
-- com ele fica monocromático, e aí `string`, `função` e `variável` viram a mesma
-- cor. O tokyonight já vem com o LazyVim, cobre treesitter, LSP e os plugins
-- todos, e tem uma paleta com contraste resolvido. Então giramos o matiz dela
-- inteiro até cair no tom do wallpaper, preservando as relações entre as cores.
--
-- Os fundos, esses sim, saem direto do degradê — são os mesmos degraus que o
-- kitty e o Quickshell usam, então o editor encaixa no resto da tela.
--
-- Parte do rice em ~/rice. Carregado como plugin local pelo lazy.nvim.

local M = {}

-- Ajustes -------------------------------------------------------------------

-- Matiz de referência do tokyonight: o azul #7aa2f7, que ancora a paleta dele.
-- O giro aplicado é (matiz do wallpaper - este).
local ANCHOR = "#7aa2f7"

-- Abaixo desta saturação a cor de origem é cinza demais pra dar um matiz
-- confiável: girar a paleta por um matiz quase aleatório deixaria as cores sem
-- relação nenhuma com a tela. Nesse caso o tokyonight fica como é.
local MIN_SOURCE_SAT = 0.05

-- Teto de saturação do comentário e das bordas. O degradê do bnchroma vem com a
-- saturação da cor de origem, e num wallpaper forte o comentário sairia vivo o
-- bastante pra competir com a sintaxe — justo o contrário do que ele é.
local MUTED_SAT = 0.22

-- O quanto a saturação das cores de sintaxe é puxada pra do wallpaper.
-- 0 = mantém a do tokyonight. 1 = adota a do wallpaper (pode sumir).
local SAT_PULL = 0.30

local PALETTE_FILE = vim.env.HOME .. "/.cache/bnsplit/nvim-palette.json"

-- Cores que NÃO giram, porque carregam significado e não estilo: vermelho de
-- erro, verde de linha adicionada e por aí. Girar isso trocaria o recado.
local KEEP = { "error", "warning", "info", "hint", "todo", "git", "gitSigns", "diff", "none" }

-- Cor ------------------------------------------------------------------------

local function hex2rgb(hex)
  hex = hex:gsub("#", "")
  if #hex ~= 6 then return nil end
  return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

local function rgb2hsl(r, g, b)
  local max, min = math.max(r, g, b), math.min(r, g, b)
  local l = (max + min) / 2
  if max == min then return 0, 0, l end
  local d = max - min
  local s = l > 0.5 and d / (2 - max - min) or d / (max + min)
  local h
  if max == r then
    h = (g - b) / d + (g < b and 6 or 0)
  elseif max == g then
    h = (b - r) / d + 2
  else
    h = (r - g) / d + 4
  end
  return h / 6, s, l
end

-- Luminância relativa (WCAG). Serve pra manter o contraste ao girar o matiz:
-- em HSL, azul e ciano com o mesmo L têm brilho percebido muito diferente, e um
-- giro ingênuo deixa metade da sintaxe escura demais pra ler.
local function luminance(r, g, b)
  local function f(c)
    return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
  end
  return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)
end

local function hue2rgb(p, q, t)
  if t < 0 then t = t + 1 end
  if t > 1 then t = t - 1 end
  if t < 1 / 6 then return p + (q - p) * 6 * t end
  if t < 1 / 2 then return q end
  if t < 2 / 3 then return p + (q - p) * (2 / 3 - t) * 6 end
  return p
end

local function hsl2rgb(h, s, l)
  if s == 0 then return l, l, l end
  local q = l < 0.5 and l * (1 + s) or l + s - l * s
  local p = 2 * l - q
  return hue2rgb(p, q, h + 1 / 3), hue2rgb(p, q, h), hue2rgb(p, q, h - 1 / 3)
end

local function hsl2hex(h, s, l)
  local r, g, b = hsl2rgb(h, s, l)
  return string.format("#%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

-- Acha o L que faz (h, s, L) ter a luminância pedida. Busca binária: a
-- luminância cresce junto com o L, então 12 passos chegam perto o bastante.
local function hsl2hex_at_luminance(h, s, target)
  local lo, hi = 0.0, 1.0
  for _ = 1, 12 do
    local mid = (lo + hi) / 2
    if luminance(hsl2rgb(h, s, mid)) < target then
      lo = mid
    else
      hi = mid
    end
  end
  return hsl2hex(h, s, (lo + hi) / 2)
end

-- Derruba a saturação até um teto, mantendo matiz e luminosidade.
local function mute(hex, ceiling)
  local r, g, b = hex2rgb(hex)
  if not r then return hex end
  local h, s, l = rgb2hsl(r, g, b)
  if s <= ceiling then return hex end
  return hsl2hex(h, ceiling, l)
end

-- Estado ---------------------------------------------------------------------

M.palette = nil

function M.load()
  local f = io.open(PALETTE_FILE, "r")
  if not f then
    M.palette = nil
    return false
  end
  local raw = f:read("*a")
  f:close()
  local ok, data = pcall(vim.json.decode, raw)
  if not ok or type(data) ~= "table" or type(data.gradient) ~= "table" or #data.gradient < 16 then
    M.palette = nil
    return false
  end
  M.palette = data
  return true
end

-- Quanto girar o matiz, e a saturação da cor de origem.
local function shift()
  if not M.palette then return nil end
  local sr, sg, sb = hex2rgb(M.palette.source or "")
  if not sr then return nil end
  local sh, ss = rgb2hsl(sr, sg, sb)
  if ss < MIN_SOURCE_SAT then return nil end
  local ar, ag, ab = hex2rgb(ANCHOR)
  local ah = rgb2hsl(ar, ag, ab)
  return (sh - ah) % 1, ss
end

local function tint(hex, delta, srcsat)
  local r, g, b = hex2rgb(hex)
  if not r then return hex end
  local h, s = rgb2hsl(r, g, b)
  if s < 0.02 then return hex end -- cinza puro não tem matiz pra girar
  local ns = math.max(0, math.min(1, s + (srcsat - s) * SAT_PULL))
  -- Mantém o brilho percebido da cor original, não o L do HSL.
  return hsl2hex_at_luminance((h + delta) % 1, ns, luminance(r, g, b))
end

local function darker(a, b)
  local ar, ag, ab = hex2rgb(a)
  local br, bg_, bb = hex2rgb(b)
  if not ar then return b end
  if not br then return a end
  return luminance(ar, ag, ab) <= luminance(br, bg_, bb) and a or b
end

-- O que o tokyonight chama ---------------------------------------------------

-- Os fundos saem do degradê mesmo quando a cor de origem é cinza demais pra
-- girar o matiz: é o que faz o editor casar com o terminal e com a barra.
function M.on_colors(c)
  if not M.palette then return end
  local g = M.palette.gradient
  local delta, srcsat = shift()

  if delta then
    for key, value in pairs(c) do
      if type(value) == "string" and not vim.tbl_contains(KEEP, key) then
        c[key] = tint(value, delta, srcsat)
      end
    end
  end

  -- Fundos. O `background` vem do scripts/dark-bg: é o tom mais escuro do
  -- wallpaper, o mesmo que o kitty usa. Sem ele (paleta antiga) cai no g[2],
  -- que era o fundo de antes. O editor tem que casar com o terminal — se o
  -- fundo do nvim descolar do fundo da janela, aparece uma moldura.
  local bg = M.palette.background or g[2]
  -- O degrau mais escuro do degradê pode ter ficado mais claro que o fundo;
  -- nesse caso o "mais escuro ainda" é o próprio fundo.
  local bg_dark = darker(g[1], bg)

  c.bg = bg
  c.bg_dark = bg_dark
  c.bg_dark1 = bg_dark
  c.bg_float = bg
  c.bg_popup = bg
  c.bg_sidebar = bg
  c.bg_statusline = bg
  c.bg_highlight = g[3]
  c.bg_visual = g[4]
  c.bg_search = g[5]
  c.fg_gutter = mute(g[4], MUTED_SAT)
  c.border = mute(g[4], MUTED_SAT)
  c.black = bg_dark
  c.terminal_black = g[7]
  c.dark3 = g[5]
  c.dark5 = g[6]

  -- Texto.
  c.fg = g[15]
  c.fg_float = g[15]
  c.fg_dark = g[13]
  c.fg_sidebar = g[13]
  -- Comentário nunca compete com a sintaxe: matiz do wallpaper, saturação no teto.
  c.comment = mute(g[8], MUTED_SAT)
end

function M.on_highlights(hl, c)
  if not M.palette then return end
  -- O tokyonight deixa a janela flutuante com fundo diferente do normal; aqui
  -- tudo usa o mesmo degrau, então a borda é o que separa.
  hl.NormalFloat = { fg = c.fg_float, bg = c.bg_float }
  hl.FloatBorder = { fg = c.border, bg = c.bg_float }
  hl.WinSeparator = { fg = c.border, bg = c.bg }
end

-- Retingir ao vivo -----------------------------------------------------------

local poll

function M.reload()
  if not M.load() then return end
  local scheme = vim.g.colors_name
  if scheme then
    -- Reaplicar o colorscheme refaz os grupos com a paleta nova.
    pcall(vim.cmd.colorscheme, scheme)
  end
end

function M.setup(opts)
  opts = opts or {}
  M.load()

  if opts.watch == false then return end

  -- fs_poll em vez de fs_event: o bnchroma reescreve o arquivo, e watcher de
  -- inode para de disparar quando o arquivo é substituído. 1 s de intervalo é
  -- um stat por segundo — custo nenhum.
  poll = vim.uv.new_fs_poll()
  if not poll then return end
  poll:start(PALETTE_FILE, 1000, vim.schedule_wrap(function()
    M.reload()
  end))

  vim.api.nvim_create_autocmd("VimLeavePre", {
    callback = function()
      if poll then
        poll:stop()
        poll = nil
      end
    end,
  })
end

return M

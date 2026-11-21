-- Tema do neovim seguindo o wallpaper (bnchroma). Parte do rice em ~/rice.
-- Este arquivo é um symlink pra ~/rice/nvim/plugins-bnchroma.lua, posto aqui
-- pelo scripts/link-config. A implementação fica em ~/rice/nvim/bnchroma/.
--
-- Substitui o `nord` que estava em lua/plugins/colorscheme.lua.

local bnchroma_dir = vim.fn.expand("~/rice/nvim/bnchroma")

return {
  -- Plugin local: o lazy põe o `lua/` dele no runtimepath, então o
  -- `require("bnchroma")` funciona. priority alta pra carregar antes do tema.
  {
    dir = bnchroma_dir,
    name = "bnchroma",
    lazy = false,
    priority = 1100,
    config = function()
      require("bnchroma").setup()
    end,
  },

  {
    "folke/tokyonight.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      style = "night",
      transparent = false,
      styles = {
        sidebars = "normal",
        floats = "normal",
      },
      on_colors = function(c)
        require("bnchroma").on_colors(c)
      end,
      on_highlights = function(hl, c)
        require("bnchroma").on_highlights(hl, c)
      end,
    },
  },

  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "tokyonight",
    },
  },
}

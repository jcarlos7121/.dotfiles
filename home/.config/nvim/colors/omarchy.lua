-- `:colorscheme omarchy` applies whatever colorscheme the current Omarchy
-- system theme uses (see lua/plugins/omarchy-theme.lua), so Themery can offer
-- "Omarchy" as one of its themes. Linux/Omarchy only.
local theme_file = vim.fn.expand("~/.local/state/omarchy/current/theme/neovim.lua")

local ok, spec = pcall(dofile, theme_file)
local colorscheme
if ok and type(spec) == "table" then
  for _, entry in ipairs(spec) do
    if entry[1] == "LazyVim/LazyVim" then
      colorscheme = entry.opts and entry.opts.colorscheme
    end
  end
end

if not colorscheme then
  vim.notify("No Omarchy theme to follow (" .. theme_file .. ")", vim.log.levels.WARN)
  return
end

-- Neovim silently ignores :colorscheme while another colors file is still
-- loading, so switch once this one has finished.
vim.schedule(function()
  vim.o.background = "dark"
  -- The theme's plugin is registered lazy; load it before switching.
  pcall(require("lazy.core.loader").colorscheme, colorscheme)
  vim.cmd.colorscheme(colorscheme)
end)

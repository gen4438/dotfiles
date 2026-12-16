-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out,                            "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

-- Setup lazy.nvim
local os = vim.loop.os_uname().sysname
local plugin_dir
if vim.g.vscode then
  plugin_dir = "_vscode/plugins"
elseif os == "Windows_NT" then
  plugin_dir = "_windows/plugins"
else
  plugin_dir = "plugins"
end

require("lazy").setup({
  spec = {
    -- VSCode環境では vscode/plugins、通常環境では plugins を使用
    { import = plugin_dir },
  },
  -- Configure any other settings here. See the documentation for more details.
  -- colorscheme that will be used when installing plugins.
  -- install = { colorscheme = { "habamax" } },
  -- dev = true のプラグインは手元の開発用ディレクトリを優先する
  dev = { path = "~/Projects/neovim", fallback = true },
  -- automatically check for plugin updates
  checker = { enabled = false },
})

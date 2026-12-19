-- Environment-specific configurations
-- This file handles platform-specific settings, external tool detection, and environment variables

local M = {}

-- Helper function to check if a command exists
local function command_exists(cmd)
  -- Use vim.fn.executable() which works cross-platform
  return vim.fn.executable(cmd) == 1
end

-- Helper function to get environment variable with fallback
local function get_env_or_default(env_var, default_value)
  return os.getenv(env_var) or default_value
end

-- Helper function to add directory to PATH if not already present
M.add_to_path = function(dir)
  if not dir or dir == '' then
    return
  end
  
  -- Ensure the directory exists
  if vim.fn.isdirectory(dir) == 0 then
    return
  end
  
  local path_sep = M.is_windows() and ';' or ':'
  local current_path = vim.env.PATH or ''
  
  -- Normalize directory separators for comparison
  local normalized_dir = dir:gsub('\\', '/')
  local paths = vim.split(current_path, path_sep)
  
  -- Check if directory is already in PATH
  for _, p in ipairs(paths) do
    if p:gsub('\\', '/'):lower() == normalized_dir:lower() then
      return -- Already in PATH
    end
  end
  
  -- Add to PATH
  vim.env.PATH = dir .. path_sep .. current_path
end

-- Python configuration
M.setup_python = function()
  if vim.fn.has('unix') == 1 then
    -- Try multiple common Python paths in order of preference
    local python_paths = {
      vim.fn.expand('$HOME/.local/share/nvim-venv/bin/python'),  -- dedicated neovim venv
    }
    
    for _, path in ipairs(python_paths) do
      if vim.fn.executable(path) == 1 then
        vim.g.python3_host_prog = path
        break
      end
    end
    
    -- If no specific neovim python found, let neovim find system python
    if not vim.g.python3_host_prog and command_exists('python3') then
      vim.g.python3_host_prog = vim.fn.exepath('python3')
    end
  elseif vim.fn.has('win32') == 1 then
    local win_python_paths = {
      vim.fn.expand('$HOME/venv_neovim/Scripts/python.exe'),
      -- Scoop の python (shims\python3.exe は pyenv shim と誤判定されるため実体を指定)
      vim.fn.expand('$HOME/scoop/apps/python/current/python.exe'),
      vim.fn.expand('$HOME/AppData/Local/Programs/Python/Python*/python.exe'),
    }
    
    for _, path in ipairs(win_python_paths) do
      if vim.fn.executable(path) == 1 then
        vim.g.python3_host_prog = path
        break
      end
    end
  end
end

-- Node.js configuration
M.setup_nodejs = function()
  if M.is_windows() then
    -- Windows-specific Node.js detection
    -- Try nvm-windows first
    local nvm_home = vim.env.NVM_HOME
    if nvm_home then
      local nvm_symlink = nvm_home .. '\\nodejs\\node.exe'
      if vim.fn.executable(nvm_symlink) == 1 then
        vim.g.node_host_prog = nvm_symlink
        -- Also add npm global directory to PATH if using nvm
        local npm_path = nvm_home .. '\\nodejs'
        M.add_to_path(npm_path)
      end
    end
    
    -- Try fnm on Windows
    if command_exists('fnm') then
      local handle = io.popen('fnm exec --using default -- where node 2>NUL')
      if handle then
        local node_path = handle:read("*a")
        handle:close()
        if node_path and node_path:match("%S") then
          -- Take the first line if multiple paths are returned
          local first_path = node_path:match("^([^\r\n]+)")
          if first_path then
            vim.g.node_host_prog = first_path:gsub("%s+", "")
          end
        end
      end
    end
    
    -- Add npm global directory to PATH for Windows
    -- This ensures npm global packages (like tree-sitter-cli) are accessible
    local appdata = vim.env.APPDATA
    if appdata then
      local npm_global_path = appdata .. '\\npm'
      M.add_to_path(npm_global_path)
    end
  else
    -- Unix-like systems
    -- mise manages node, so just use whatever is on PATH
  end

  -- Use neovim-node-host from PATH (installed via npm install -g neovim)
  if command_exists('neovim-node-host') then
    vim.g.node_host_prog = vim.fn.exepath('neovim-node-host')
  end
end

-- Clipboard configuration for SSH/WSL environments
M.setup_clipboard = function()
  -- Only configure special clipboard for SSH or WSL environments without GUI
  if vim.fn.has("gui_running") == 1 then
    return
  end
  
  -- SSH_CONNECTION alone is unreliable: it is not propagated into tmux/screen
  -- panes or across sudo/su, so a yank there would fall back to the X11
  -- provider and hang for tens of seconds. Check SSH_TTY / SSH_CLIENT too.
  local is_ssh = vim.env.SSH_CONNECTION ~= nil
    or vim.env.SSH_TTY ~= nil
    or vim.env.SSH_CLIENT ~= nil
  local is_wsl = vim.env.WSL_DISTRO_NAME ~= nil
  local is_remote = is_ssh or is_wsl
  
  if is_remote then
    vim.opt.clipboard = "unnamedplus"

    -- Write-only OSC 52 clipboard.
    -- Windows Terminal does not reply to OSC 52 read queries, so any
    -- synchronous "read clipboard" path would hang Neovim for tens of
    -- seconds. We therefore never query the terminal: copy writes via
    -- OSC 52, and paste returns the unnamed register locally.
    local function osc52_copy(lines, _)
      local text = table.concat(lines, "\n")
      local b64 = vim.base64.encode(text)
      local seq = string.format("\027]52;c;%s\027\\", b64)
      io.stdout:write(seq)
    end

    local function paste()
      return {
        vim.fn.split(vim.fn.getreg('"'), "\n"),
        vim.fn.getregtype('"'),
      }
    end

    vim.g.clipboard = {
      name = "OSC 52 (write-only)",
      copy = {
        ["+"] = osc52_copy,
        ["*"] = osc52_copy,
      },
      paste = {
        ["+"] = paste,
        ["*"] = paste,
      },
    }
  end
end

-- Resolve default memo directory for the current platform
M.get_default_memo_dir = function()
  if M.is_android() then
    -- Android/Termux: place under shared Documents so Obsidian can access it
    local storage_docs = vim.fn.expand('~/storage/documents')
    if vim.fn.isdirectory(storage_docs) == 1 then
      return storage_docs .. '/my-notes'
    end
    local storage_shared = vim.fn.expand('~/storage/shared')
    if vim.fn.isdirectory(storage_shared) == 1 then
      return storage_shared .. '/Documents/my-notes'
    end
  end

  local default_memo_dirs = {
    vim.fn.expand('~/Documents/my-notes'),
    vim.fn.expand('~/my-notes'),
    vim.fn.expand('~/Projects/my-notes'),
  }

  for _, dir in ipairs(default_memo_dirs) do
    if vim.fn.isdirectory(dir) == 1 then
      return dir
    end
  end

  -- If no existing directory found, use the first default
  return default_memo_dirs[1]
end

-- Environment variables setup
M.setup_env_vars = function()
  -- Memo directory configuration
  if not vim.env.MEMO_DIR or vim.env.MEMO_DIR == '' then
    vim.env.MEMO_DIR = M.get_default_memo_dir()
  end
  
  -- Set up other useful environment variables
  if not vim.env.EDITOR then
    vim.env.EDITOR = 'nvim'
  end
  
  if not vim.env.VISUAL then
    vim.env.VISUAL = 'nvim'
  end
end

-- Platform detection utilities
M.is_windows = function()
  return vim.fn.has('win32') == 1 or vim.fn.has('win64') == 1
end

M.is_mac = function()
  return vim.fn.has('macunix') == 1
end

M.is_linux = function()
  return vim.fn.has('unix') == 1 and not M.is_mac()
end

M.is_android = function()
  return vim.fn.has('android') == 1
    or vim.env.TERMUX_VERSION ~= nil
    or (vim.env.PREFIX ~= nil and vim.env.PREFIX:find('com.termux', 1, true) ~= nil)
end

M.is_wsl = function()
  return vim.env.WSL_DISTRO_NAME ~= nil
end

M.is_ssh = function()
  return vim.env.SSH_CONNECTION ~= nil
end

-- Windows shell configuration
M.setup_windows_shell = function()
  if not M.is_windows() then
    return
  end
  
  -- Check for MSYS2 bash from Scoop installation path
  local scoop_msys_bash = vim.fn.expand('~/scoop/apps/msys2/current/usr/bin/bash.exe')
  local system_msys_bash = 'C:/msys64/usr/bin/bash.exe'
  
  if vim.fn.executable(scoop_msys_bash) == 1 then
    vim.opt.shell = scoop_msys_bash
    vim.opt.shellcmdflag = '-c'
    vim.opt.shellquote = ''
    vim.opt.shellxquote = ''
    -- Set SHELL environment variable for :terminal
    vim.env.SHELL = scoop_msys_bash
  elseif vim.fn.executable(system_msys_bash) == 1 then
    vim.opt.shell = system_msys_bash
    vim.opt.shellcmdflag = '-c'
    vim.opt.shellquote = ''
    vim.opt.shellxquote = ''
    -- Set SHELL environment variable for :terminal
    vim.env.SHELL = system_msys_bash
  -- Fallback to PowerShell
  elseif require('config.pwsh').path() then
    -- MSIX 版 pwsh (アプリ実行エイリアス) にも対応したパス解決 (lua/config/pwsh.lua)
    local pwsh = require('config.pwsh').path()
    -- 実体のパスは "C:\Program Files\..." と空白を含むので 'shell' ではクォートする
    vim.opt.shell = pwsh:find(' ') and ('"' .. pwsh .. '"') or pwsh
    vim.opt.shellcmdflag = '-NoLogo -NoProfile -ExecutionPolicy RemoteSigned -Command'
    vim.opt.shellquote = ''
    vim.opt.shellxquote = ''
    vim.env.SHELL = pwsh
  elseif vim.fn.executable('powershell') == 1 then
    vim.opt.shell = 'powershell'
    vim.opt.shellcmdflag = '-NoLogo -NoProfile -ExecutionPolicy RemoteSigned -Command'
    vim.opt.shellquote = ''
    vim.opt.shellxquote = ''
    vim.env.SHELL = 'powershell'
  -- Final fallback to cmd
  else
    vim.opt.shell = 'cmd'
    vim.opt.shellcmdflag = '/c'
    vim.opt.shellquote = ''
    vim.opt.shellxquote = '"'
    vim.env.SHELL = 'cmd'
  end
end

-- Curl configuration for corporate proxy environments
M.setup_curl = function()
  if vim.env.CURL_HOME and vim.env.CURL_HOME ~= '' then
    return
  end

  -- Use _curlrc in nvim config dir (generated from _curlrc.tmpl by chezmoi)
  local curlrc_dir = vim.fn.stdpath('config')
  local curlrc_path = curlrc_dir .. '/_curlrc'
  if vim.fn.filereadable(curlrc_path) == 1 and vim.fn.getfsize(curlrc_path) > 0 then
    vim.env.CURL_HOME = curlrc_dir
  end
end

-- Main setup function
M.setup = function()
  local ok_proxy, proxy = pcall(require, 'config.proxy')
  if ok_proxy then
    proxy.setup()
  end
  M.setup_python()
  M.setup_nodejs()
  M.setup_clipboard()
  M.setup_env_vars()
  M.setup_curl()
  M.setup_windows_shell()
end

return M
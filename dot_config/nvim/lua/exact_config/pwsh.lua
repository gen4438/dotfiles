-- pwsh (PowerShell 7) の実行パスを解決する
--
-- winget の PowerShell 7.6+ は MSIX 版で、PATH 上の pwsh.exe は
-- %LOCALAPPDATA%\Microsoft\WindowsApps のアプリ実行エイリアス (reparse point) になる。
-- neovim はエイリアスを実行できない (executable() が 0、system() が E475) ため、
-- readlink でリンク先の実体 (C:\Program Files\WindowsApps\Microsoft.PowerShell_<ver>_...\pwsh.exe) を使う。
-- リンク先は起動のたびに読むので、pwsh を更新してバージョン入りのパスが変わっても追従する。
local M = {}

local resolved = false
local cache = nil

---@return string? path 実行可能な pwsh のパス。見つからなければ nil
function M.path()
  if resolved then
    return cache
  end
  resolved = true
  if vim.fn.executable("pwsh") == 1 then
    cache = "pwsh"
  elseif vim.fn.has("win32") == 1 then
    local alias = vim.fs.joinpath(vim.env.LOCALAPPDATA or "", "Microsoft", "WindowsApps", "pwsh.exe")
    local target = vim.uv.fs_readlink(alias)
    if target and vim.fn.executable(target) == 1 then
      cache = target
    end
  end
  return cache
end

return M

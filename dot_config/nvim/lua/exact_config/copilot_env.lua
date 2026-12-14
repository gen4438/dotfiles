-- この環境で GitHub Copilot を使えるかどうかを自動判定するモジュール
--
-- サインアウトや契約終了の後も認証ファイルは残るため、ファイルの有無だけでは判定できない。
-- そこで language server に checkStatus を問い合わせ、結果をキャッシュして次回以降の起動判定に使う。
-- 未サインインと契約終了は区別せず、どちらも「使えない」として自動起動も通知もしない。
local M = {}

local cache_path = vim.fs.joinpath(vim.fn.stdpath("state"), "copilot_status.json")

-- 再確認の間隔 (秒)。使えない環境では、契約の再開などに早めに気づけるよう短くする
local TTL_OK = 24 * 60 * 60
local TTL_NG = 60 * 60

-- 確定した結果として扱う状態 (通信エラーなどでそれ以外が返ったときは前回の結果を維持する)
local DEFINITE = { OK = true, NotAuthorized = true, NotSignedIn = true }

local function read_cache()
  local ok, data = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(cache_path), "\n"))
  end)
  return ok and type(data) == "table" and data or {}
end

local cache = read_cache()

-- 前回の確認で Copilot を使えたか
M.enabled = cache.status == "OK"

-- 認証情報の痕跡があるか (使えるとは限らない)。判定用の language server を mason で入れる条件に使う
function M.has_credentials()
  for _, key in ipairs({ "GITHUB_COPILOT_TOKEN", "GH_COPILOT_TOKEN" }) do
    if (vim.env[key] or "") ~= "" then
      return true
    end
  end
  local dirs = { vim.env.XDG_CONFIG_HOME or "", vim.fn.expand("~/.config") }
  if vim.fn.has("win32") == 1 then
    table.insert(dirs, vim.env.LOCALAPPDATA or "")
  end
  for _, dir in ipairs(dirs) do
    for _, name in ipairs({ "auth.db", "apps.json", "hosts.json" }) do
      if dir ~= "" and vim.fn.filereadable(vim.fs.joinpath(dir, "github-copilot", name)) == 1 then
        return true
      end
    end
  end
  return false
end

-- mason でインストールした copilot-language-server のパス (未インストールなら nil)
function M.server_path()
  local path = vim.fs.joinpath(
    vim.fn.stdpath("data"),
    "mason",
    "bin",
    vim.fn.has("win32") == 1 and "copilot-language-server.cmd" or "copilot-language-server"
  )
  return vim.fn.executable(path) == 1 and path or nil
end

-- language server に状態を問い合わせてキャッシュを更新する。使えるようになっていたら copilot.lua を読み込む
function M.refresh()
  local server = M.server_path()
  if not server or not M.has_credentials() then
    return
  end

  local function ignore()
    return vim.NIL
  end
  local settings = {}
  local ok_proxy, proxy = pcall(require, "config.proxy")
  if ok_proxy and proxy.url then
    settings.http = { proxy = proxy.url, proxyStrictSSL = false }
  end

  vim.lsp.start({
    name = "copilot_status_check",
    cmd = { server, "--stdio" },
    settings = settings,
    -- サインイン状態はエディタ名ごとに管理されるため、copilot.lua と同じ名前を使う
    init_options = {
      editorInfo = { name = "Neovim", version = tostring(vim.version()) },
      editorPluginInfo = { name = "copilot.lua", version = "1.0.0" },
    },
    handlers = {
      ["window/showMessageRequest"] = ignore,
      ["window/showMessage"] = ignore,
      ["window/logMessage"] = ignore,
    },
    on_init = function(client)
      client:notify("workspace/didChangeConfiguration", { settings = settings })
      client:request("checkStatus", vim.empty_dict(), function(err, result)
        client:stop(true)
        if err or type(result) ~= "table" or not DEFINITE[result.status] then
          return
        end
        vim.fn.mkdir(vim.fs.dirname(cache_path), "p")
        vim.fn.writefile({ vim.json.encode({ status = result.status, checked_at = os.time() }) }, cache_path)
        M.enabled = result.status == "OK"
        if M.enabled then
          require("lazy").load({ plugins = { "copilot.lua" } })
        end
      end)
    end,
  }, { attach = false })
end

-- copilot.lua の読み込み時に呼ぶ。使えない環境で手動起動された場合は `:Copilot auth` で
-- サインインした可能性があるので、キャッシュを破棄して次回起動時に必ず再確認させる
function M.on_load()
  if not M.enabled then
    vim.fn.delete(cache_path)
  end
end

-- 起動後、前回の確認から時間が経っていればバックグラウンドで再確認する
function M.setup()
  vim.api.nvim_create_autocmd("User", {
    pattern = "VeryLazy",
    once = true,
    callback = function()
      local age = os.time() - (tonumber(cache.checked_at) or 0)
      if age >= (M.enabled and TTL_OK or TTL_NG) then
        M.refresh()
      end
    end,
  })
end

return M

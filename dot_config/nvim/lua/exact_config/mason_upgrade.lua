-- mason でインストール済みのパッケージを最新版へ更新する
-- (:MasonUpdate はレジストリを更新するだけでパッケージ本体は更新しない)
--
-- 対話利用: :MasonUpgradeAll
-- headless (chezmoi apply から呼ぶ):
--   nvim --headless "+lua require('config.mason_upgrade').headless()"

local M = {}

local function log(msg)
  if #vim.api.nvim_list_uis() == 0 then
    io.stdout:write("[mason] " .. msg .. "\n")
  else
    vim.schedule(function()
      vim.notify(msg, vim.log.levels.INFO, { title = "mason" })
    end)
  end
end

---@param on_done fun(failed: string[])
function M.upgrade_all(on_done)
  local ok_reg, registry = pcall(require, "mason-registry")
  if not ok_reg then
    log("failed to load mason-registry")
    return on_done({ "mason-registry" })
  end

  -- mason のコールバックは fast コンテキストで呼ばれることがあるため schedule_wrap する
  registry.update(vim.schedule_wrap(function(success, err)
    if not success then
      log("failed to update registry: " .. tostring(err))
      return on_done({ "registry" })
    end

    local targets = {}
    for _, pkg in ipairs(registry.get_installed_packages()) do
      if not pkg:is_installing() then
        local ok, latest = pcall(pkg.get_latest_version, pkg)
        local current = pkg:get_installed_version()
        if ok and latest and current ~= latest then
          table.insert(targets, { pkg = pkg, from = current or "?", to = latest })
        end
      end
    end

    if #targets == 0 then
      log("all packages are up to date")
      return on_done({})
    end

    local remaining = #targets
    local failed = {}
    for _, t in ipairs(targets) do
      log(("upgrading %s %s -> %s"):format(t.pkg.name, t.from, t.to))
      t.pkg:install({ version = t.to }, vim.schedule_wrap(function(ok, result)
        if ok then
          log(("upgraded %s to %s"):format(t.pkg.name, t.to))
        else
          log(("failed to upgrade %s (%s)"):format(t.pkg.name, tostring(result)))
          table.insert(failed, t.pkg.name)
        end
        remaining = remaining - 1
        if remaining == 0 then
          on_done(failed)
        end
      end))
    end
  end))
end

-- 完了 (起動時の ensure_installed によるインストールを含む) まで待ってから終了する
function M.headless(timeout_ms)
  timeout_ms = timeout_ms or 30 * 60 * 1000

  -- 起動直後に ensure_installed で始まったインストールも待機対象にする
  local pending_startup = {}
  local ok_reg, registry = pcall(require, "mason-registry")
  if ok_reg then
    for _, pkg in ipairs(registry.get_all_packages()) do
      if pkg:is_installing() then
        table.insert(pending_startup, pkg)
      end
    end
  end

  local done, failed = false, {}
  M.upgrade_all(function(f)
    failed = f
    done = true
  end)

  local finished = vim.wait(timeout_ms, function()
    if not done then
      return false
    end
    for _, pkg in ipairs(pending_startup) do
      if pkg:is_installing() then
        return false
      end
    end
    return true
  end, 200)

  if not finished then
    log("timed out")
    vim.cmd("cquit 1")
  elseif #failed > 0 then
    vim.cmd("cquit 1")
  else
    vim.cmd("qall!")
  end
end

vim.api.nvim_create_user_command("MasonUpgradeAll", function()
  M.upgrade_all(function(failed)
    if #failed > 0 then
      log("failed to upgrade: " .. table.concat(failed, ", "))
    end
  end)
end, { desc = "mason のインストール済みパッケージを最新版へ更新" })

return M

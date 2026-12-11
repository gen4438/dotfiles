-- ネイティブ LSP 共通設定 (coc.nvim からの移行)
local M = {}

local function set_document_highlight_colors()
  vim.api.nvim_set_hl(0, "LspReferenceText", { bg = "#5c5c0a", fg = "#ffffff" })
  vim.api.nvim_set_hl(0, "LspReferenceRead", { bg = "#5c5c0a", fg = "#ffffff" })
  vim.api.nvim_set_hl(0, "LspReferenceWrite", { bg = "#c2780a", fg = "#ffffff" })
end

function M.setup()
  -- 診断表示設定
  vim.diagnostic.config({
    virtual_text = true,
    severity_sort = true,
    float = {
      border = "rounded",
      source = "if_many",
    },
  })

  -- 全 LSP 共通 capabilities (blink.cmp と連携)
  local ok_blink, blink = pcall(require, "blink.cmp")
  if ok_blink then
    vim.lsp.config("*", {
      capabilities = blink.get_lsp_capabilities(),
    })
  end

  -- Lua LSP
  vim.lsp.config("lua_ls", {
    settings = {
      Lua = {
        diagnostics = {
          globals = { "vim", "Snacks" },
        },
        workspace = {
          checkThirdParty = false,
        },
        telemetry = {
          enable = false,
        },
      },
    },
  })

  -- Emmet LSP (emmet-vim の代替)
  vim.lsp.config("emmet_language_server", {
    filetypes = {
      "css",
      "eruby",
      "html",
      "htmldjango",
      "javascriptreact",
      "less",
      "pug",
      "sass",
      "scss",
      "svelte",
      "typescriptreact",
      "vue",
    },
  })

  -- tombi (TOML LSP: mason でインストールしたものを使用)
  local mason_tombi = vim.fs.joinpath(
    vim.fn.stdpath("data"),
    "mason",
    "bin",
    vim.fn.has("win32") == 1 and "tombi.cmd" or "tombi"
  )
  if vim.fn.executable(mason_tombi) == 1 then
    vim.lsp.config("tombi", {
      cmd = { mason_tombi, "lsp" },
    })
    vim.lsp.enable("tombi")
  end

  -- Windows: PowerShell Editor Services (mason でインストールしたものを使用)
  if vim.fn.has("win32") == 1 then
    local pses_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "packages", "powershell-editor-services")
    local pwsh = require("config.pwsh").path()
    if vim.fn.isdirectory(pses_dir) == 1 and pwsh then
      vim.lsp.config("powershell_es", {
        bundle_path = pses_dir,
        shell = pwsh,
      })
      vim.lsp.enable("powershell_es")
    end
  end

  -- 診断移動 (旧 coc.lua 互換の [g / ]g)
  vim.keymap.set("n", "[g", function()
    vim.diagnostic.jump({ count = -1, float = true })
  end, { desc = "Previous diagnostic" })
  vim.keymap.set("n", "]g", function()
    vim.diagnostic.jump({ count = 1, float = true })
  end, { desc = "Next diagnostic" })

  -- ドキュメントハイライト配色 (旧 CocHighlight* と同等の視認性を維持)
  local lsp_group = vim.api.nvim_create_augroup("NativeLspConfig", { clear = true })
  set_document_highlight_colors()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = lsp_group,
    callback = set_document_highlight_colors,
    desc = "Apply custom LSP reference highlight colors",
  })

  -- :Format コマンド (旧 coc.lua 互換)
  vim.api.nvim_create_user_command("Format", function()
    vim.lsp.buf.format({ async = true })
  end, { desc = "Format current buffer via LSP" })

  -- LspAttach 時のバッファローカルキーマップ＆ハイライト
  vim.api.nvim_create_autocmd("LspAttach", {
    group = lsp_group,
    callback = function(ev)
      local bufnr = ev.buf
      local client = vim.lsp.get_client_by_id(ev.data.client_id)

      local function map(mode, lhs, rhs, desc)
        vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, silent = true, desc = desc })
      end

      -- 定義・参照・実装・型定義ジャンプ (Snacks.picker 連携)
      map("n", "gd", function() Snacks.picker.lsp_definitions() end, "Go to definition")
      map("n", "gD", function() Snacks.picker.lsp_declarations() end, "Go to declaration")
      map("n", "gr", function() Snacks.picker.lsp_references() end, "Go to references")
      map("n", "gi", function() Snacks.picker.lsp_implementations() end, "Go to implementation")
      map("n", "gy", function() Snacks.picker.lsp_type_definitions() end, "Go to type definition")

      -- ホバー表示 (旧 coc.lua の K)
      map("n", "K", function()
        local cw = vim.fn.expand("<cword>")
        if vim.tbl_contains({ "vim", "help" }, vim.bo.filetype) then
          vim.cmd("help " .. cw)
        else
          vim.lsp.buf.hover({ border = "rounded" })
        end
      end, "Show documentation")

      -- リネーム・コードアクション・コードレンズ
      map("n", "<leader>rn", vim.lsp.buf.rename, "Rename symbol")
      map({ "n", "x" }, "<leader>a", vim.lsp.buf.code_action, "Code action")
      map("n", "<leader>ac", vim.lsp.buf.code_action, "Code action (cursor)")
      map("n", "<leader>qf", vim.lsp.buf.code_action, "Quick fix")
      map("n", "<leader>cl", vim.lsp.codelens.run, "Code lens action")

      -- フォーマット (旧 coc.lua 互換)
      map({ "n", "x" }, "<localleader>f", function()
        vim.lsp.buf.format({ async = true })
      end, "Format buffer/selection")
      map({ "n", "x" }, "<C-p>", function()
        vim.lsp.buf.format({ async = true })
      end, "Format buffer/selection")

      -- 一覧系 (旧 CocList 互換)
      map("n", "<localleader>a", function() Snacks.picker.diagnostics() end, "Show diagnostics")
      map("n", "<localleader>o", function() Snacks.picker.lsp_symbols() end, "Document outline")
      map("n", "<localleader>s", function() Snacks.picker.lsp_workspace_symbols() end, "Workspace symbols")

      -- カーソル停止時のシンボルハイライト (旧 coc.lua の CursorHold ハイライト相当)
      if client and client:supports_method("textDocument/documentHighlight") then
        local hl_group = vim.api.nvim_create_augroup("LspDocHighlight_" .. bufnr, { clear = true })
        vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
          group = hl_group,
          buffer = bufnr,
          callback = vim.lsp.buf.document_highlight,
        })
        vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
          group = hl_group,
          buffer = bufnr,
          callback = vim.lsp.buf.clear_references,
        })
      end
    end,
  })
end

return M

-- ネイティブ LSP 共通設定 (coc.nvim からの移行)
local M = {}

local function set_document_highlight_colors()
  vim.api.nvim_set_hl(0, "LspReferenceText", { bg = "#5c5c0a", fg = "#ffffff" })
  vim.api.nvim_set_hl(0, "LspReferenceRead", { bg = "#5c5c0a", fg = "#ffffff" })
  vim.api.nvim_set_hl(0, "LspReferenceWrite", { bg = "#c2780a", fg = "#ffffff" })
end

-- rumdl (Markdown の lint + 整形) を現在のバッファで切り替える。
-- 自動起動しない 100KB 超のファイルでも、必要なときだけ使えるようにする
local function toggle_rumdl()
  local buf = vim.api.nvim_get_current_buf()
  local clients = vim.lsp.get_clients({ bufnr = buf, name = "rumdl" })
  if #clients > 0 then
    for _, client in ipairs(clients) do
      vim.lsp.buf_detach_client(buf, client.id)
      if vim.tbl_isempty(client.attached_buffers) then
        client:stop()
      end
    end
    vim.notify("rumdl: off")
    return
  end
  if vim.bo[buf].filetype ~= "markdown" and not vim.api.nvim_buf_get_name(buf):match("%.md$") then
    vim.notify("rumdl: not a Markdown buffer", vim.log.levels.WARN)
    return
  end
  local config = vim.deepcopy(vim.lsp.config.rumdl)
  -- サイズ制限つきの root_dir 関数を置き換える (.git がなければ nil = 単一ファイルとして起動)
  config.root_dir = vim.fs.root(buf, ".git")
  -- bigfile 扱いのバッファでも Markdown として渡す
  config.get_language_id = function()
    return "markdown"
  end
  if vim.lsp.start(config, { bufnr = buf }) then
    vim.notify("rumdl: on")
  end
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

  -- rumdl (Markdown の lint + 整形)
  -- 旧 coc-settings.json の markdownlint.config と同じく行長と素の URL は許容する
  vim.lsp.config("rumdl", {
    init_options = {
      disableRules = { "MD013", "MD034" },
    },
    -- 編集のたびに文書全体を調べ直すため、100KB 超では入力が重くなる。大きいファイルでは起動しない
    -- (:RumdlToggle / <Space>ml で一時的に有効化できる)
    root_dir = function(bufnr, on_dir)
      if vim.fn.getfsize(vim.api.nvim_buf_get_name(bufnr)) <= 100 * 1024 then
        on_dir(vim.fs.root(bufnr, ".git"))
      end
    end,
  })

  -- Python: import 整理と整形・lint は ruff、型チェックと hover は pyright に任せる
  vim.lsp.config("pyright", {
    settings = {
      pyright = { disableOrganizeImports = true },
    },
  })
  vim.lsp.config("ruff", {
    on_attach = function(client)
      client.server_capabilities.hoverProvider = false
    end,
  })

  -- Go / Rust (旧 coc-settings.json の設定を踏襲)
  vim.lsp.config("gopls", {
    settings = {
      gopls = { staticcheck = true },
    },
  })
  vim.lsp.config("rust_analyzer", {
    settings = {
      ["rust-analyzer"] = {
        check = { command = "clippy" },
      },
    },
  })

  -- mason を使わず PATH 上のものを利用するサーバー (未インストールの環境では有効化しない)
  for _, server in ipairs({ "ruff", "clangd" }) do
    if vim.fn.executable(server) == 1 then
      vim.lsp.enable(server)
    end
  end

  -- Termux: mason のバイナリが動かないため pkg 版を使う (packages/termux.txt で導入)
  if require("config.environment").is_android() then
    local mason_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "mason")
    for server, cmd in pairs({
      lua_ls = "lua-language-server",
      marksman = "marksman",
      rust_analyzer = "rust-analyzer",
    }) do
      local path = vim.fn.exepath(cmd)
      -- mason 側にしかない場合は起動できないので有効化しない
      if path ~= "" and not vim.startswith(path, mason_dir) then
        vim.lsp.enable(server)
      end
    end
  end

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

  vim.api.nvim_create_user_command("RumdlToggle", toggle_rumdl, { desc = "Toggle rumdl (lint + format) for current buffer" })

  -- フォーマット (旧 coc.lua 互換)。LSP のないバッファでも prettier を使えるようグローバルに設定する
  local format = require("config.format_setup").format
  vim.api.nvim_create_user_command("Format", format, { desc = "Format current buffer" })
  vim.keymap.set({ "n", "x" }, "<localleader>f", format, { desc = "Format buffer/selection" })
  vim.keymap.set({ "n", "x" }, "<C-p>", format, { desc = "Format buffer/selection" })

  -- :OR コマンド (import 整理。旧 coc.lua 互換)
  vim.api.nvim_create_user_command("OR", function()
    vim.lsp.buf.code_action({
      context = { only = { "source.organizeImports" }, diagnostics = {} },
      apply = true,
    })
  end, { desc = "Organize imports via LSP" })

  -- 選択範囲を構文単位で拡張 (旧 coc-range-select)。パーサーがなければ LSP を使う
  vim.keymap.set({ "n", "x" }, "<C-s>", function()
    if vim.fn.mode() == "n" then
      vim.cmd("normal! v")
    end
    if vim.treesitter.select and vim.treesitter.get_parser(nil, nil, { error = false }) then
      vim.treesitter.select("parent", vim.v.count1)
    else
      vim.lsp.buf.selection_range(vim.v.count1)
    end
  end, { desc = "Expand selection" })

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
      map({ "n", "x" }, "<leader>aa", vim.lsp.buf.code_action, "Code action")
      map("n", "<leader>ac", vim.lsp.buf.code_action, "Code action (cursor)")
      map("n", "<leader>as", function()
        vim.lsp.buf.code_action({ context = { only = { "source" }, diagnostics = {} } })
      end, "Code action (source)")
      local function refactor()
        vim.lsp.buf.code_action({ context = { only = { "refactor" }, diagnostics = {} } })
      end
      map("n", "<leader>rf", refactor, "Refactor")
      map({ "n", "x" }, "<leader>rr", refactor, "Refactor")
      map("n", "<leader>qf", vim.lsp.buf.code_action, "Quick fix")
      map("n", "<leader>cl", vim.lsp.codelens.run, "Code lens action")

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

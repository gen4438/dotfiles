-- ネイティブ LSP 設定 (Unix / Linux / macOS)

-- Termux: mason の Linux 向けバイナリが動かないサーバーは pkg 版を使う (lsp_setup.lua で有効化)
local pkg_servers = require("config.environment").is_android() and { "lua_ls", "marksman", "rust_analyzer" } or {}

return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    cmd = "RumdlToggle",
    keys = {
      { "<Space>ml", "<cmd>RumdlToggle<CR>", desc = "Toggle rumdl (Markdown lint + format)" },
    },
    dependencies = {
      "williamboman/mason.nvim",
      {
        "williamboman/mason-lspconfig.nvim",
        opts = {
          -- 旧 coc_global_extensions の主要言語 + emmet_language_server
          ensure_installed = vim.tbl_filter(function(server)
            return not vim.tbl_contains(pkg_servers, server)
          end, {
            "lua_ls",
            "pyright",
            "ts_ls",
            "html",
            "cssls",
            "jsonls",
            "yamlls",
            "bashls",
            "vimls",
            "eslint",
            "emmet_language_server",
            -- Markdown: rumdl = lint + 整形 (coc-markdownlint / coc-prettier の代替)、marksman = 見出し・リンクの補完とジャンプ
            "rumdl",
            "marksman",
            -- mise の shim と rustup の proxy が互いを呼び合い起動できないことがあるため mason で入れる
            "rust_analyzer",
            -- ruff / clangd は PATH 上のものを使う (lsp_setup.lua で有効化)
            "glsl_analyzer",
            -- gopls の導入には go が必要
            vim.fn.executable("go") == 1 and "gopls" or nil,
          }),
          -- copilot-language-server は copilot.lua が起動する (copilot_env.lua 参照)。
          -- ここでも有効化すると二重に起動し、使わない環境でもファイルを開くだけで起動するため除外する
          automatic_enable = { exclude = vim.list_extend({ "copilot" }, pkg_servers) },
        },
      },
      "saghen/blink.cmp",
    },
    config = function()
      require("config.lsp_setup").setup()
    end,
  },
  -- 整形 (coc-prettier の代替。キーは lsp_setup.lua で設定)
  {
    "stevearc/conform.nvim",
    lazy = true,
    cmd = "ConformInfo",
    opts = function()
      return require("config.format_setup").opts()
    end,
  },
  -- LSP のない linter (mypy)
  {
    "mfussenegger/nvim-lint",
    ft = "python",
    config = function()
      local lint = require("lint")
      -- mason の mypy は専用の venv で動くため、プロジェクト側の Python を渡して依存を解決させる
      table.insert(lint.linters.mypy.args, function()
        local venv = vim.env.VIRTUAL_ENV
          or vim.fs.find(".venv", { upward = true, type = "directory", path = vim.fn.expand("%:p:h") })[1]
        local python = venv and vim.fs.joinpath(venv, "bin", "python") or ""
        if vim.fn.executable(python) ~= 1 then
          python = vim.fn.exepath("python3")
        end
        return "--python-executable=" .. python
      end)

      local function run()
        if vim.bo.filetype == "python" and vim.bo.buftype == "" and vim.fn.executable("mypy") == 1 then
          lint.try_lint("mypy", { cwd = vim.fs.root(0, { "pyproject.toml", "mypy.ini", "setup.cfg", ".git" }) })
        end
      end
      -- mypy はディスク上のファイルを読むので、開いたときと保存時に実行する
      vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost" }, {
        group = vim.api.nvim_create_augroup("NvimLint", { clear = true }),
        callback = run,
      })
      run()
    end,
  },
}

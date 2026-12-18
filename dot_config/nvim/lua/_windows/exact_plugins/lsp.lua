-- ネイティブ LSP 設定 (Windows 環境)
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
          -- 旧 Windows 用 coc_global_extensions 準拠 + emmet_language_server
          -- (tombi / powershell-editor-services は non-neovim-packages.lua の mason で管理)
          ensure_installed = {
            "lua_ls",
            "html",
            "cssls",
            "jsonls",
            "yamlls",
            "emmet_language_server",
            -- Markdown: rumdl = lint + 整形 (coc-markdownlint / coc-prettier の代替)、marksman = 見出し・リンクの補完とジャンプ
            "rumdl",
            "marksman",
            "glsl_analyzer",
            -- gopls の導入には go が必要
            vim.fn.executable("go") == 1 and "gopls" or nil,
          },
          -- copilot-language-server は copilot.lua が起動する (copilot_env.lua 参照)。
          -- ここでも有効化すると二重に起動し、使わない環境でもファイルを開くだけで起動するため除外する
          automatic_enable = { exclude = { "copilot" } },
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
}

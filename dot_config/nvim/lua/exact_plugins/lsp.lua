-- ネイティブ LSP 設定 (Unix / Linux / macOS)
return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      "williamboman/mason.nvim",
      {
        "williamboman/mason-lspconfig.nvim",
        opts = {
          -- 旧 coc_global_extensions の主要言語 + emmet_language_server
          ensure_installed = {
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
            -- 必要に応じて以下も追加可能 (ツールチェインが必要なサーバー):
            -- "gopls", "clangd", "rust_analyzer", "vue_ls",
          },
          automatic_enable = true,
        },
      },
      "saghen/blink.cmp",
    },
    config = function()
      require("config.lsp_setup").setup()
    end,
  },
}

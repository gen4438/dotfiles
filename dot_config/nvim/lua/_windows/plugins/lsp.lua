-- ネイティブ LSP 設定 (Windows 環境)
return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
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

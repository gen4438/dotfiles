-- neovim プラグイン以外で必要なパッケージをインストールする

return {
  {
    "williamboman/mason.nvim",
    lazy = false,
    opts = {
      -- Termux: mason に残った動かないバイナリより pkg 版を優先する
      PATH = require("config.environment").is_android() and "append" or "prepend",
      ensure_installed = {
        -- TOML LSP (lsp_setup.lua で tombi を有効化)
        "tombi",
        -- 整形 (format_setup.lua) と型チェック (lsp.lua の nvim-lint)
        "prettier",
        "mypy",
        -- Copilot の認証情報がある環境のみ (使えるかどうかの判定と copilot.lua で使用)
        require("config.copilot_env").has_credentials() and "copilot-language-server" or nil,
      },
    },
    config = function(_, opts)
      require("mason").setup(opts)
      -- :MasonUpgradeAll を定義 (chezmoi apply 時の一括更新にも使用)
      require("config.mason_upgrade")
      -- ensure_installed のパッケージを自動インストール
      local registry = require("mason-registry")
      for _, name in ipairs(opts.ensure_installed or {}) do
        local ok, pkg = pcall(registry.get_package, name)
        if ok and not pkg:is_installed() then
          pkg:install()
        end
      end
    end,
  },
}

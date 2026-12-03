-- neovim プラグイン以外で必要なパッケージをインストールする

return {
  {
    "williamboman/mason.nvim",
    lazy = false,
    opts = {
      ensure_installed = {
        -- coc-toml が使う TOML LSP。coc-toml 自身のダウンローダーはプロキシ非対応なので mason で入れる
        -- (パスは coc.lua で tombi.path に設定)
        "tombi",
        -- PowerShell LSP (coc-powershell の代替。coc.lua で languageserver として登録)
        "powershell-editor-services",
      },
    },
    config = function(_, opts)
      require("mason").setup(opts)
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

-- conform.nvim 共通設定 (Unix / Windows 共通)
-- 外部フォーマッタの指定がない filetype は LSP で整形する (Markdown は rumdl、Python は ruff など)
local M = {}

function M.opts()
  local formatters_by_ft = {}
  for _, ft in ipairs({
    "css",
    "graphql",
    "html",
    "javascript",
    "javascriptreact",
    "json",
    "jsonc",
    "less",
    "scss",
    "typescript",
    "typescriptreact",
    "yaml",
  }) do
    formatters_by_ft[ft] = { "prettier" }
  end

  return {
    formatters_by_ft = formatters_by_ft,
    default_format_opts = {
      -- prettier が未インストールの場合も LSP で整形する
      lsp_format = "fallback",
      timeout_ms = 5000,
    },
  }
end

function M.format()
  require("conform").format({ async = true })
end

return M

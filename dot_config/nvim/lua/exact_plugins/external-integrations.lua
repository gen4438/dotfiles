-- 外部ツール連携
return {
  -- vim内の文字列をブラウザで開く
  {
    'tyru/open-browser.vim',
    lazy = true,
    keys = {
      { "<leader>gf", "<Plug>(openbrowser-smart-search)", mode = "n" },
      { "<leader>gf", "<Plug>(openbrowser-smart-search)", mode = "v" },
    }
  },

  -- vim内の文字列をgoogle翻訳
  -- translate-shell が必要
  { 'VincentCordobes/vim-translate',        lazy = true },

  -- DB
  {
    'tpope/vim-dadbod',
    lazy = true,
    cmd = "DB",
  },

  {
    'kristijanhusak/vim-dadbod-ui',
    dependencies = {
      'tpope/vim-dadbod',
      'kristijanhusak/vim-dadbod-completion',
    },
    lazy = true,
    cmd = {
      'DBUI',
      'DBUIToggle',
      'DBUIAddConnection',
      'DBUIFindBuffer',
    },
    init = function()
      -- Your DBUI configuration
      vim.g.db_ui_use_nerd_fonts = 1
    end,
  },
  { 'kristijanhusak/vim-dadbod-completion', ft = { 'sql', 'mysql', 'plsql' }, lazy = true },

  -- .envの読み込み
  {
    'tpope/vim-dotenv',
    lazy = true,
    cmd = {
      "Dotenv"
    },
  },
}

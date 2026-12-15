-- コーディング支援ツール (emmet-vim は emmet_language_server + blink.cmp へ移行)
return {
  -- snippets
  {
    'SirVer/ultisnips',
    enabled = true,
    -- blink.cmp の ultisnips ソース (blink.compat 経由) で使うため、挿入モードで読み込む
    event = 'InsertEnter',
    dependencies = {
      'honza/vim-snippets',
    },
    cmd = {
      'UltiSnipsEdit',
      'SnacksSnippets',
      'FzfSnippets',
    },
    cond = function()
      return vim.fn.has('python3') == 1
    end,
    keys = {
      {
        ";fs",
        function()
          require("config.ultisnips_snacks").pick()
        end,
        mode = "n",
        desc = "Pick UltiSnips snippet",
      },
    },
    init = function()
      vim.g.UltiSnipsSnippetDirectories = { vim.fn.stdpath("config") .. "/UltiSnips", 'UltiSnips' }
      vim.g.UltiSnipsExpandTrigger = "<c-s>"
    end,
    config = function()
      require("config.ultisnips_snacks").setup()
    end,
  },
  {
    'honza/vim-snippets',
    lazy = true,
    config = function()
      vim.g.ultisnips_python_style = "google"
    end,
  },

  -- 括弧・クォートの自動補完 (coc-pairs の代替)
  {
    'windwp/nvim-autopairs',
    event = 'InsertEnter',
    opts = {
      disable_filetype = { 'snacks_picker_input', 'snacks_input' },
    },
  },

  -- コメント操作
  {
    'numToStr/Comment.nvim',
    lazy = true,
    event = 'BufEnter',
    config = function()
      require('Comment').setup {
        ignore = '^$',
        pre_hook = require('ts_context_commentstring.integrations.comment_nvim').create_pre_hook(),
      }
    end,
  },
  -- react jsx, tsx のコメント
  {
    'JoosepAlviste/nvim-ts-context-commentstring',
    lazy = true,
    opts = {
      enable_autocmd = false,
    },
  },
}

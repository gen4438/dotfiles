-- Git 関連 (Git 操作・ブラウザ表示は snacks.nvim の lazygit / picker / gitbrowse へ移行)
return {
  -- Gitの追加/削除/変更された行を行番号の左に表示
  -- { 'airblade/vim-gitgutter', lazy = true },
  {
    'lewis6991/gitsigns.nvim',
    event = "BufRead",
    keys = {
      {
        ']c',
        function()
          if vim.wo.diff then
            vim.cmd.normal({ ']c', bang = true })
          else
            require('gitsigns').nav_hunk('next')
          end
        end,
        mode = 'n',
        desc = "Next git hunk"
      },
      {
        '[c',
        function()
          if vim.wo.diff then
            vim.cmd.normal({ '[c', bang = true })
          else
            require('gitsigns').nav_hunk('prev')
          end
        end,
        mode = 'n',
        desc = "Previous git hunk"
      },
    },
    config = function()
      require('gitsigns').setup {
        signs                        = {
          add          = { text = '+' },
          change       = { text = '┃' },
          delete       = { text = '-' },
          topdelete    = { text = '‾' },
          changedelete = { text = '~' },
          untracked    = { text = '┆' },
        },
        signs_staged                 = {
          add          = { text = '+' },
          change       = { text = '┃' },
          delete       = { text = '-' },
          topdelete    = { text = '‾' },
          changedelete = { text = '~' },
          untracked    = { text = '┆' },
        },
        signs_staged_enable          = true,
        signcolumn                   = true,  -- Toggle with `:Gitsigns toggle_signs`
        numhl                        = false, -- Toggle with `:Gitsigns toggle_numhl`
        linehl                       = false, -- Toggle with `:Gitsigns toggle_linehl`
        word_diff                    = false, -- Toggle with `:Gitsigns toggle_word_diff`
        watch_gitdir                 = {
          follow_files = true
        },
        auto_attach                  = true,
        attach_to_untracked          = false,
        current_line_blame           = false, -- Toggle with `:Gitsigns toggle_current_line_blame`
        current_line_blame_opts      = {
          virt_text = true,
          virt_text_pos = 'eol', -- 'eol' | 'overlay' | 'right_align'
          delay = 1000,
          ignore_whitespace = false,
          virt_text_priority = 100,
          use_focus = true,
        },
        current_line_blame_formatter = '<author>, <author_time:%R> - <summary>',
        sign_priority                = 6,
        update_debounce              = 100,
        status_formatter             = nil,   -- Use default
        max_file_length              = 40000, -- Disable if file is longer than this (in lines)
        preview_config               = {
          -- Options passed to nvim_open_win
          border = 'single',
          style = 'minimal',
          relative = 'cursor',
          row = 0,
          col = 1
        },
      }

      vim.o.statusline = vim.o.statusline .. "%{get(b:,'gitsigns_status','')}"

      -- " ステータスラインに統計情報を表示
      -- function! GitStatus()
      --   let [a,m,r] = GitGutterGetHunkSummary()
      --   return printf('+%d ~%d -%d', a, m, r)
      -- endfunction
    end,
  },

  -- -- git commitのメッセージ編集画面をいい感じにする
  -- { 'rhysd/committia.vim',           lazy = true },

}

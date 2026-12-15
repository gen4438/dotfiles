-- エディタの機能を拡張するプラグイン
return {
  {
    "folke/which-key.nvim",
    lazy = true,
    event = "VeryLazy",
    opts = {
      preset = "modern",
      triggers = {
        { "<auto>", mode = "nxso" },
        { ";", mode = { "n", "x" } },
        { "s", mode = { "n" } },
      },
      spec = {
        { ";", group = "Picker / AI / Outline", mode = { "n", "x" } },
        { ";f", group = "Find" },
        { ";g", group = "Grep / Git", mode = { "n", "x" } },
        { ";l", group = "LSP" },
        { ";c", group = "Copilot / AI", mode = { "n", "x" } },
        { ";a", group = "Aerial" },
        { ";d", group = "Diff" },
        { "<leader>g", group = "Git", mode = { "n", "v" } },
        { "s", group = "Window / Buffer" },
      },
    },
    keys = {
      {
        "<leader>?",
        function()
          require("which-key").show({ global = false })
        end,
        desc = "Buffer Local Keymaps (which-key)",
      },
    }
  },

  -- * による検索を便利に
  {
    'haya14busa/vim-asterisk',
    lazy = true,
    config = function()
      -- To enable keepCursor feature:
      vim.g['asterisk#keeppos'] = 1
    end,
    keys = {
      { '*',  '<Plug>(asterisk-z*)',  mode = { "n", "x" }, desc = "Search forward (keep cursor)" },
      { '#',  '<Plug>(asterisk-z#)',  mode = { "n", "x" }, desc = "Search backward (keep cursor)" },
      { 'g*', '<Plug>(asterisk-gz*)', mode = { "n", "x" }, desc = "Search forward partial" },
      { 'g#', '<Plug>(asterisk-gz#)', mode = { "n", "x" }, desc = "Search backward partial" },
    }
  },

  -- session management
  {
    'Shatur/neovim-session-manager',
    lazy = true,
    -- event = 'VimEnter',
    -- dependencies = { 'nvim-lua/plenary.nvim' },
    keys = {
      { "<leader>so", ":SessionManager load_current_dir_session<CR>", mode = "n", desc = "Load current dir session" },
      { "<leader>sf", ":SessionManager load_session<CR>",             mode = "n", desc = "Load session" },
      { "<leader>ss", ":SessionManager save_current_session<CR>",     mode = "n", desc = "Save current session" },
      { "<leader>sd", ":SessionManager delete_session<CR>",           mode = "n", desc = "Delete session" },
    },
    opts = function()
      local Path = require('plenary.path')
      local config = require('session_manager.config')
      return {
        sessions_dir = Path:new(vim.fn.stdpath('data'), 'sessions'), -- The directory where the session files will be saved.
        session_filename_to_dir = session_filename_to_dir,           -- Function that replaces symbols into separators and colons to transform filename into a session directory.
        dir_to_session_filename = dir_to_session_filename,           -- Function that replaces separators and colons into special symbols to transform session directory into a filename. Should use `vim.uv.cwd()` if the passed `dir` is `nil`.
        autoload_mode = config.AutoloadMode.Disabled,                -- Define what to do when Neovim is started without arguments. See "Autoload mode" section below. (Disabled, CurrentDir, LastSession, GitSession)
        autosave_last_session = true,                                -- Automatically save last session on exit and on session switch.
        autosave_ignore_not_normal = true,                           -- Plugin will not save a session when no buffers are opened, or all of them aren't writable or listed.
        autosave_ignore_dirs = {},                                   -- A list of directories where the session will not be autosaved.
        autosave_ignore_filetypes = {                                -- All buffers of these file types will be closed before the session is saved.
          'gitcommit',
          'gitrebase',
        },
        autosave_ignore_buftypes = { "nowrite" }, -- All buffers of these bufer types will be closed before the session is saved.
        autosave_only_in_session = false,         -- Always autosaves session. If true, only autosaves after a session is active.
        max_path_length = 256,                    -- Shorten the display path if length exceeds this threshold. Use 0 if don't want to shorten the path at all.
      }
    end
  },

  -- visual modeの範囲選択を簡単に
  {
    'terryma/vim-expand-region',
    lazy = true,
    event = "BufEnter",
    keys = {
      { "v", "<Plug>(expand_region_expand)", mode = "x", desc = "Expand region" },
    },

  },

  -- 指定文字での整列
  {
    'junegunn/vim-easy-align',
    lazy = true,
    keys = {
      { "<C-e><C-a>", "<Plug>(EasyAlign)", mode = "x", desc = "Align text (visual)" },
      { "<C-e><C-a>", "<Plug>(EasyAlign)", mode = "n", desc = "Align text (normal)" },
    }
  },

  -- テーブル整形
  {
    'dhruvasagar/vim-table-mode',
    lazy = true,
    cmd = { "TableModeToggle", "TableModeEnable", "Tableize", "TableModeRealign" },
    keys = {
      "<leader>tm",
      -- 選択範囲 (CSV など) をテーブルに変換。normal の ,t* はテーマ切替などに使うので visual のみ
      { "<leader>tt", "<Plug>(table-mode-tableize)", mode = "x", desc = "Tableize selection" },
    },
    init = function()
      -- プラグイン標準の ,tt (normal / visual) を作らせない。visual は上の keys で定義
      vim.g.table_mode_disable_tableize_mappings = 1
    end,
  },

  -- 矩形選択に対して:<range>!<filter>を実行
  {
    'vim-scripts/vis',
    lazy = true,
    cmd = { "B", "S" },
  },

  -- ファイル内での別位置の行を始点としたdiff
  {
    'AndrewRadev/linediff.vim',
    lazy = true,
    cmd = {
      "Linediff",
    },
    keys = {
      { "<localleader>ld", ":Linediff<CR>", mode = { "n", "x" }, desc = "Compare lines/selection" }
    }
  },

  -- 矢印キーで線を引ける
  {
    'vim-scripts/DrawIt',
    lazy = true,
    cmd = {
      "DrawItStart",
      "DrawItStop",
    },
    -- keys = {
    --   { '<leader>di', '<Plug>DrawItStart', mode = 'n' },
    --   { '<leader>ds', '<Plug>DrawItStop',  mode = 'n' },
    -- }
  },

  -- テキストオブジェクト拡張 (引数, next/last など)
  {
    'echasnovski/mini.ai',
    lazy = true,
    event = 'VeryLazy',
    opts = {
      custom_textobjects = {
        f = false, -- treesitter-textobjects の function を優先
      },
      -- カーソル位置から検索する行数
      n_lines = 50,
    },
  },

  -- Abbreviation + Substitution + Coercion
  {
    'tpope/vim-abolish',
    lazy = true,
    event = { "BufReadPost", "BufNewFile" },
    -- Uses built-in coercion mappings:
    -- crm        (MixedCase)
    -- crc        (camelCase)
    -- crs        (snake_case)
    -- cru        (UPPER_CASE)
    -- cr-        (dash-case)
    -- cr.        (dot.case)
    -- cr<space>  (space case)
    -- crt        (Title Case)
  },

  -- テンプレート
  {
    'mattn/vim-sonictemplate',
    lazy = true,
    init = function()
      vim.g.sonictemplate_vim_template_dir = vim.fn.stdpath('config') .. '/sonictemplate'
    end,
    cmd = { "SonicTemplate" },
  },

  -- vimのコマンドの実行結果をバッファに出力
  {
    'vim-scripts/ViewOutput',
    lazy = true,
    cmd = { "VO" },
  },

  -- 行末の空白を強調
  {
    'bronson/vim-trailing-whitespace',
    lazy = true,
    event = 'BufEnter',
    init = function()
      vim.g.extra_whitespace_ignored_filetypes = {
        "blink-cmp-menu",
        "blink-cmp-documentation",
        "blink-cmp-signature",
        "snacks_picker_list",
        "snacks_picker_input",
        "snacks_picker_preview",
        "snacks_notif",
        "snacks_notif_history",
        "snacks_input",
        "snacks_win",
        "oil",
        "aerial",
        "help",
        "lazy",
        "mason",
        "qf",
        "checkhealth",
      }
    end,
    config = function()
      local ignored_set = {}
      for _, ft in ipairs(vim.g.extra_whitespace_ignored_filetypes or {}) do
        ignored_set[ft] = true
      end

      -- blink.cmp / snacks.nvim 等のフローティングウィンドウや特殊バッファでは強調を解除
      local function clear_extra_whitespace(win)
        if not vim.api.nvim_win_is_valid(win) then
          return
        end
        local buf = vim.api.nvim_win_get_buf(win)
        local cfg = vim.api.nvim_win_get_config(win)
        local is_float = cfg and cfg.relative and cfg.relative ~= ""
        if is_float or vim.bo[buf].buftype ~= "" or ignored_set[vim.bo[buf].filetype] then
          vim.api.nvim_win_call(win, function()
            for _, m in ipairs(vim.fn.getmatches(win)) do
              if m.group == "ExtraWhitespace" then
                pcall(vim.fn.matchdelete, m.id, win)
              end
            end
            vim.cmd("silent! syntax clear ExtraWhitespace")
          end)
        end
      end

      local group = vim.api.nvim_create_augroup("FixTrailingWhitespaceFloats", { clear = true })
      vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter", "WinNew", "FileType", "CmdlineEnter", "CmdlineChanged" }, {
        group = group,
        callback = function()
          vim.schedule(function()
            for _, win in ipairs(vim.api.nvim_list_wins()) do
              clear_extra_whitespace(win)
            end
          end)
        end,
      })
    end,
    cmd = { "FixWhitespace" },
  },

  -- 指定ワードをハイライト
  {
    't9md/vim-quickhl',
    lazy = true,
    keys = {
      { "<space>h", "<Plug>(quickhl-manual-this)",  mode = { "n", "x" }, desc = "Highlight word/selection" },
      { "<space>H", "<Plug>(quickhl-manual-reset)", mode = { "n", "x" }, desc = "Clear all highlights" },
    }
  },

  -- -- display chunks
  -- {
  --   "shellRaining/hlchunk.nvim",
  --   -- lazy = true,
  --   event = { "BufReadPre", "BufNewFile" },
  --   dependencies = { "nvim-treesitter/nvim-treesitter" },
  --   opts = {
  --     chunk = {
  --       enable = true,
  --     }
  --   }
  -- },

  -- -- カラーコードに色付け
  -- {
  --   'norcalli/nvim-colorizer.lua',
  --   lazy = true,
  --   enabled = false,
  --   cmd = 'ColorizerToggle',
  --   keys = {
  --     { "<c-c><c-c>", ":ColorizerToggle<CR>" },
  --   }
  -- },

  -- カラーピッカー
  {
    'uga-rosa/ccc.nvim',
    lazy = true,
    init = function()
      vim.opt.termguicolors = true
    end,
    opts = {
    },
    cmd = {
      "CccPick",
      "CccHighlighterToggle",
    },
    keys = {
      { "<c-c><c-p>", ":CccPick<cr>",              mode = "n", desc = "Color picker" },
      { "<c-c><c-p>", "<Plug>(ccc-insert)",        mode = "i", desc = "Insert color" },
      { "<c-c><c-p>", "<Plug>(ccc-select-color)",  mode = "x", desc = "Select color" },
      { "<c-c><c-c>", ":CccHighlighterToggle<cr>", mode = "n", desc = "Toggle color highlighter" },
    }
  },

  {
    'anuvyklack/help-vsplit.nvim',
    opts = {
      always = true,  -- Always open help in a vertical split.
      side = 'right', -- 'left' or 'right'
      buftype = { 'help' },
      filetype = { 'man' }
    }
  }
}

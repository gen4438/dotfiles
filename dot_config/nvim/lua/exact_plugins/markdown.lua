-- ドキュメント作成ツール
return {
  {
    'preservim/vim-markdown',
    ft = 'markdown',
    lazy = true,
    -- event = 'BufReadPre',
    dependencies = {
      'godlygeek/tabular',
    },
    init = function()
      vim.g.vim_markdown_new_list_item_indent = 0
      vim.g.vim_markdown_auto_insert_bullets = 1
      vim.g.vim_markdown_folding_disabled = 1
      vim.g.markdown_recommended_style = 0
    end,
  },
  {
    'godlygeek/tabular',
    ft = { 'markdown' },
    cmd = { "Tabularize" },
    lazy = true,
  },

  -- markdownのプレビュー表示 こっちの方が軽い
  {
    'previm/previm',
    lazy = true,
    init = function()
      vim.g.previm_enable_realtime = 1
      vim.g.previm_disable_default_css = 1
      vim.g.previm_custom_css_path = vim.fn.stdpath('config') .. '/misc/github-markdown.css'
    end,
    ft = { 'markdown' },
    dependencies = {
      'tyru/open-browser.vim',
    },
    cmd = { "PrevimOpen" },
    keys = {
      { "<c-k>v", ":PrevimOpen<CR>", mode = "n", desc = "Preview markdown (previm)" },
    }
  },

  -- markdownのプレビュー表示 こっちの方がきれい
  {
    "iamcco/markdown-preview.nvim",
    cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
    lazy = true,
    build = function()
      -- install without yarn or npm
      vim.cmd [[Lazy load markdown-preview.nvim]]
      vim.fn["mkdp#util#install"]()
    end,
    ft = { "markdown" },
    keys = {
      -- Available plugs: <Plug>MarkdownPreview, <Plug>MarkdownPreviewStop, <Plug>MarkdownPreviewToggle
      { "<leader>mv", "<Plug>MarkdownPreview", mode = "n", desc = "Preview markdown (browser)" },
    },
    config = function()
      vim.g.mkdp_refresh_slow                 = 1
      vim.g.mkdp_auto_start                   = 0
      vim.g.mkdp_auto_close                   = 0
      vim.g.mkdp_combine_preview              = 0
      vim.g.mkdp_combine_preview_auto_refresh = 0
      vim.g.mkdp_echo_preview_url             = 1
      -- vim.g.mkdp_theme                        = 'dark'
      -- vim.g.mkdp_open_to_the_world            = 1
      -- vim.g.mkdp_open_ip                      = ""
      -- vim.g.mkdp_port                         = "8080"
    end,
  },

  -- -- TOC作成
  -- {
  --   'mzlogin/vim-markdown-toc',
  --   lazy = true,
  --   ft = { 'markdown' },
  -- },

  -- -- markdown で クリップボードの画像を貼り付け
  -- {
  --   'img-paste-devs/img-paste.vim',
  --   lazy = true,
  --   ft = { 'markdown' },
  --   config = function()
  --     -- " there are some defaults for image directory and image name, you can change them
  --     vim.g.mdip_imgdir = 'img'
  --     vim.g.mdip_imgname = 'image'
  --   end,
  --   keys = {
  --     { "<leader>p", ":call mdip#MarkdownClipboardImage()<CR>", mode = "n", noremap = true, silent = true, desc = "Paste image from clipboard" }
  --   }
  -- },

  -- Neovim 内で markdown を装飾表示
  {
    'MeanderingProgrammer/render-markdown.nvim',
    ft = { 'markdown' },
    lazy = true,
    dependencies = {
      'nvim-treesitter/nvim-treesitter',
      'nvim-tree/nvim-web-devicons',
    },
    ---@module 'render-markdown'
    ---@type render.md.UserConfig
    opts = {
      -- 起動時は無効にする（<Space>mr でトグル）
      enabled = false,
      -- vim-markdown が conceal を制御するので render-markdown 側では変更しない
      win_options = {
        conceallevel = { default = vim.o.conceallevel, rendered = 2 },
        -- anti_conceal=false のまま concealcursor='' だとカーソル行だけ生記号が露出して崩れるため
        -- Normal/Command モードではカーソル行も conceal を維持する (Insert 時は生テキストで編集可能)
        concealcursor = { default = vim.o.concealcursor, rendered = 'nc' },
      },
      -- カーソル行でもレンダリングを維持する
      anti_conceal = { enabled = false },
    },
    config = function(_, opts)
      require('render-markdown').setup(opts)

      -- 幅が足りず折り返し描画になった表の行は、カーソルが乗ると anti_conceal=false でも
      -- 強制的に生テキストへ戻され、その行だけ表が崩れる (プラグイン側に設定項目なし)。
      -- anti_conceal 無効時は描画を維持するよう内部関数を上書きする。
      -- 内部 API なので、構造が変わっていたら何もしない。
      local ok, ui = pcall(require, 'render-markdown.core.ui')
      local updater = ok and ui.updater
      if not (updater and updater.hide) then
        return
      end
      local env = require('render-markdown.lib.env')
      local hide = updater.hide
      updater.hide = function(self, extmark, range)
        local mark = extmark:get()
        if mark.replace and not self.config.anti_conceal.enabled then
          return not env.mode.is(self.mode, env.mode.join(self.config.render_modes, mark.modes))
        end
        return hide(self, extmark, range)
      end
    end,
    keys = {
      { '<Space>mr', '<cmd>RenderMarkdown toggle<CR>', mode = 'n', desc = 'Toggle render-markdown' },
    },
  },

  -- code fence の中身を編集
  -- AckslD/nvim-FeMaco.lua (using fork with nvim-treesitter 1.0 compatibility)
  {
    'gen4438/nvim-FeMaco.lua',
    lazy = true,
    ft = { 'markdown' },
    dependencies = { "nvim-treesitter/nvim-treesitter" },
    opts = {
      -- デフォルトは float window だが vsplit に変更
      prepare_buffer = function()
        local buf = vim.api.nvim_create_buf(false, false)
        vim.api.nvim_command('vsplit')
        vim.api.nvim_set_current_buf(buf)
        return vim.api.nvim_get_current_win()
      end,

      -- what to do after opening the float
      post_open_float = function(winnr)
        -- vim.wo.signcolumn = 'no'
      end,

      -- create the path to a temporary file
      create_tmp_filepath = function(filetype)
        return os.tmpname()
      end,
    },
    keys = {
      { "<leader>fe", ":FeMaco<cr>",      mode = "n", desc = "Edit code fence" },
      { "<leader>fe", ":<C-u>FeMaco<cr>", mode = "x", desc = "Edit code fence (visual)" },
    },
  }
}

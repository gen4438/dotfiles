-- 自作プラグイン
return {
  -- コードへの注釈
  {
    "gen4438/marginalia.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    lazy = true,
    event = "BufEnter",
    config = function()
      require("marginalia").setup({
        include_code = false, -- Include code block in generated Markdown (default: false)
        textobject = "A",     -- Character for text objects/navigation: ia, aa, ]a, [a
        keymaps = {
          annotate = "<leader>maa", -- Visual + Normal mode (default)
          list     = "<leader>mal", -- Normal mode (default)
          manager  = "<leader>mam", -- Normal mode (default)
          search   = "<leader>mas", -- Normal mode (default)
        },
      })
    end
  },

  -- メモ管理
  {
    "gen4438/memo.nvim",
    opts = function()
      local memo_dir = vim.fn.expand(
        (vim.env.MEMO_DIR and vim.env.MEMO_DIR ~= "") and vim.env.MEMO_DIR
          or require("config.environment").get_default_memo_dir()
      )
      return {
        -- Main directory for memos
        -- Uses MEMO_DIR environment variable if set (default configured in config.environment:
        -- ~/storage/documents/my-notes on Android/Termux, ~/Documents/my-notes otherwise)
        memo_dir = memo_dir,

        -- Git settings
        git_autocommit = false,

        -- Template settings
        template_dir = memo_dir .. "/templates",
        create_default_templates = false,

        -- Date format settings (using Lua's os.date format)
        date_format = "%Y/%m/%d",
        week_format = "%Y/%m/%d - %Y/%m/%d",
        month_format = "%Y/%m",
        year_format = "%Y",
      }
    end,
  },

  -- 表 (Markdown / TSV / CSV / スペース区切り) のスプレッドシート編集
  {
    "gen4438/masu.nvim",
    cmd = { "MasuOpen", "MasuNew" },
    opts = {
      window = "split", -- "float" | "split"
    },
  },

  -- 音声入力 (挿入位置がカーソルから独立し、話しながら別の場所を編集できる)
  {
    "gen4438/vimimi.nvim",
    dev = true, -- ~/Projects/neovim にあればそれを、なければ GitHub から取得する
    cmd = "Vimimi",
    keys = {
      { "<leader>vv", "<Cmd>Vimimi toggle<CR>", desc = "Dictation: start at the end of the line / stop" },
      { "<leader>vi", "<Cmd>Vimimi insert<CR>", desc = "Dictation: before the cursor" },
      { "<leader>va", "<Cmd>Vimimi append<CR>", desc = "Dictation: after the cursor" },
      { "<leader>vI", "<Cmd>Vimimi line_start<CR>", desc = "Dictation: start of the line" },
      { "<leader>vA", "<Cmd>Vimimi line_end<CR>", desc = "Dictation: end of the line" },
      { "<leader>vo", "<Cmd>Vimimi line_below<CR>", desc = "Dictation: new line below" },
      { "<leader>vO", "<Cmd>Vimimi line_above<CR>", desc = "Dictation: new line above" },
      { "<leader>vgg", "<Cmd>Vimimi top<CR>", desc = "Dictation: start of the buffer" },
      { "<leader>vG", "<Cmd>Vimimi bottom<CR>", desc = "Dictation: end of the buffer" },
      { "<leader>vm", "<Cmd>Vimimi append<CR>", desc = "Dictation: after the cursor" },
    },
    opts = {
      language = "ja-JP",
    },
  },
}

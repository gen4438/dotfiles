-- VSCode環境専用のプラグイン設定
-- VSCodeと競合せず、編集体験を向上させるプラグインのみを含む

return {
  -- テキスト編集を向上させるプラグイン
  -- VSCode ネイティブマルチカーソル連携 (vim-visual-multi の軽量代替)
  {
    "vscode-neovim/vscode-multi-cursor.nvim",
    event = "VeryLazy",
    cond = not not vim.g.vscode,
    opts = {
      default_mappings = true,
      no_selection = false,
    },
    keys = {
      -- <C-n>: カーソル下/選択中の単語の次の一致にマルチカーソル追加 (Insert の <C-n> 補完移動は保護)
      {
        "<C-n>",
        function()
          require("vscode-multi-cursor").addSelectionToNextFindMatch()
        end,
        mode = { "n", "x" },
        desc = "Multi-cursor: Add next match",
      },
      -- ga (Visual): 選択範囲の各行にマルチカーソル作成 (旧 vim-visual-multi の ga 再現)
      {
        "ga",
        function()
          return require("vscode-multi-cursor").create_cursor()
        end,
        mode = "x",
        expr = true,
        desc = "Multi-cursor: Create cursors on selection",
      },
    },
  },

  -- Surround text with characters
  {
    'kylechui/nvim-surround',
    enabled = true,
    event = "VeryLazy",
    keys = {
      { "!", "vip<Plug>(nvim-surround-visual-line)c", mode = { "n" }, { noremap = true, silent = false } },
      { "!", "<Plug>(nvim-surround-visual-line)c",    mode = { "x" }, { noremap = true, silent = false } },
    },
    config = function()
      local config = require("nvim-surround.config")

      require("nvim-surround").setup({
        indent_lines = false,
        surrounds = {
          -- docstring for Python
          ["d"] = {
            add = { '"""', '"""' },
            find = '""".-"""',
            delete = '^(""")().-(""")()$',
          },

          -- Print
          ["p"] = {
            add = function()
              if vim.bo.filetype == "python" then
                return { 'print(f"{', '=}")' }
              elseif vim.bo.filetype == "go" then
                return { "fmt.Println(", ")" }
              end
            end,
            find = function()
              if vim.bo.filetype == "python" then
                return config.get_selection({ pattern = 'print%(f"{.-=}"%)' })
              elseif vim.bo.filetype == "go" then
                return config.get_selection({ pattern = "fmt%.Println%b()" })
              end
            end,
            delete = (function()
              if vim.bo.filetype == "python" then
                return '^(print%(f"{)().-(=}"%))()$'
              elseif vim.bo.filetype == "go" then
                return '^(fmt%.Println%()().-(%))()$'
              end
            end)(),
          },

          -- Markdown code fence
          ["c"] = {
            add = function()
              local filetype = config.get_input("Enter the filetype: ")
              return { '```' .. filetype .. ' ', '```' }
            end,
            find = "```.-```",
            delete = "^(```.-%\n)().-(```)()$",
            change = {
              target = "^```([^\n]*)().-()()```$",
              replacement = function()
                local filetype = config.get_input("Enter the filetype: ")
                return { { filetype }, { '' } }
              end,
            },
          },
          ["!"] = {
            add = function()
              local filetype = config.get_input("Enter the filetype: ")
              return { '```' .. filetype .. ' ', '```' }
            end,
            find = "```.-```",
            delete = "^(```.-%\n)().-(```)()$",
            change = {
              target = "^```([^\n]*)().-()()```$",
              replacement = function()
                local filetype = config.get_input("Enter the filetype: ")
                return { { filetype }, { '' } }
              end,
            },
          },

          -- 全角シリーズ
          -- 「」 kagi kakko
          ["k"] = {
            add = { "「", "」" },
            find = "「.-」",
            delete = "^(「)().-(」)()$",
          },
          -- （） maru kakko
          ["m"] = {
            add = { "（", "）" },
            find = "（.-）",
            delete = "^(（)().-(）)()$",
          },
          -- 『』nijuu kagi kakko
          ["n"] = {
            add = { "『", "』" },
            find = "『.-』",
            delete = "^(『)().-(』)()$",
          },
          -- 【】sumi tuski kakko
          ["s"] = {
            add = { "【", "】" },
            find = "【.-】",
            delete = "^(【)().-(】)()$",
          },
          -- 〈〉 yama kakko
          ["y"] = {
            add = { "〈", "〉" },
            find = "〈.-〉",
            delete = "^(〈)().-(〉)()$",
          },
        },
        aliases = {
          -- dsk など打つと全角カッコを消せる
          ["K"] = { "k", "m", "n", "s", "y" },
        },
      })
    end,
  },

  -- visual modeの範囲選択を簡単に
  {
    'terryma/vim-expand-region',
    keys = {
      { "v", "<Plug>(expand_region_expand)", mode = "x", desc = "Expand region" },
    },
  },

  -- テキスト整列
  {
    'junegunn/vim-easy-align',
    keys = {
      { "<C-e><C-a>", "<Plug>(EasyAlign)", mode = "x", desc = "Align text (visual)" },
      { "<C-e><C-a>", "<Plug>(EasyAlign)", mode = "n", desc = "Align text (normal)" },
    }
  },
}

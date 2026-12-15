-- snacks.nvim 共通設定 (Unix / Windows 共通)
local M = {}

-- 通知を標準の vim.notify と同じ見た目で cmd 領域 (:messages) に出す
local function echo_notif(notif)
  local function echo()
    if notif.level == "error" then
      vim.api.nvim_echo({ { notif.msg } }, true, { err = true })
    else
      local hl = notif.level == "warn" and "WarningMsg" or nil
      vim.api.nvim_echo({ { notif.msg, hl } }, true, {})
    end
  end
  if vim.in_fast_event() then
    vim.schedule(echo)
  else
    echo()
  end
end

-- picker の候補リストで、表示範囲の上端 / 中央 / 下端へ移動する (Vim の H / M / L 相当)
---@param where "top"|"middle"|"bottom"
local function list_screen_move(picker, where)
  local list = picker.list
  local height, count = list:height(), list:count()
  if count == 0 then
    return
  end
  -- リストが逆順表示のレイアウトでは、画面の上端が番号の大きい側になる
  if list.reverse and where ~= "middle" then
    where = where == "top" and "bottom" or "top"
  end
  local first, last = list.top, math.min(list.top + height - 1, count)
  -- 端に寄せたときにリストがスクロールしないよう、Vim と同じく scrolloff の分だけ内側に止める
  local scrolloff = math.min(list.state.scrolloff, math.floor((height - 1) / 2))
  local idx
  if where == "top" then
    idx = first == 1 and 1 or first + scrolloff
  elseif where == "bottom" then
    idx = last == count and count or last - scrolloff
  else
    idx = math.floor((first + last) / 2)
  end
  list:_move(idx, true)
end

-- 候補リストを 1 ページ送る (Vim の <C-f> / <C-b> と同じく 2 行重ねる)
---@param direction 1|-1
local function list_page(picker, direction)
  picker.list:scroll(direction * math.max(picker.list:height() - 2, 1))
end

function M.opts()
  return {
    -- 有効化するモジュール（必要なもののみ）
    bigfile = {
      enabled = true,
      size = 100 * 1024, -- 旧 autocmds.lua と同じ 100KB 閾値
    },
    bufdelete = { enabled = true },
    explorer = {
      enabled = true,
      replace_netrw = false, -- oil.nvim が default_file_explorer = true のため競合を回避
    },
    git = { enabled = true },
    gitbrowse = { enabled = true },
    indent = { enabled = true },
    input = { enabled = true },
    lazygit = { enabled = true },
    -- 右上のポップアップは出さず cmd 領域に表示する。
    -- filter で false を返しても履歴には残るため ;fn での検索は使える
    notifier = {
      enabled = true,
      filter = function(notif)
        echo_notif(notif)
        return false
      end,
    },
    picker = {
      enabled = true,
      actions = {
        files_to_grep = function(picker)
          require("config.snacks_path_grep").files_to_grep(picker)
        end,
        grep_to_files = function(picker)
          require("config.snacks_path_grep").grep_to_files(picker)
        end,
        cycle_sort = function(picker)
          require("config.snacks_custom").cycle_sort(picker)
        end,
        deselect_all = function(picker)
          require("config.snacks_custom").deselect_all(picker)
        end,
        toggle_all = function(picker)
          require("config.snacks_custom").toggle_all(picker)
        end,
        -- 候補リストの各行にラベルを出し、選んだ行へカーソルを飛ばす
        flash = function(picker)
          require("flash").jump({
            pattern = "^",
            label = { after = { 0, 0 } },
            search = {
              mode = "search",
              exclude = {
                function(win)
                  return win ~= picker.list.win.win
                end,
              },
            },
            action = function(match)
              picker.list:_move(picker.list:row2idx(match.pos[1]), true, true)
            end,
          })
        end,
        noop = function() end,
        list_screen_top = function(picker) list_screen_move(picker, "top") end,
        list_screen_middle = function(picker) list_screen_move(picker, "middle") end,
        list_screen_bottom = function(picker) list_screen_move(picker, "bottom") end,
        list_page_down = function(picker) list_page(picker, 1) end,
        list_page_up = function(picker) list_page(picker, -1) end,
        edit_parent_dir = function(picker, item)
          local path = item and Snacks.picker.util.path(item)
          if not path then
            return
          end
          -- 検索場所が cwd と違っても正しく開けるよう、フルパスから求める
          local parent = vim.fn.fnameescape(vim.fn.fnamemodify(path, ":.:h"))
          picker:close()
          vim.schedule(function()
            local cmd = ":e " .. parent .. "/"
            vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(cmd, true, true, true), "n", true)
          end)
        end,
      },
      toggles = {
        sort_path = "sort:path",
        sort_time = "sort:time",
        sort_none = "sort:none",
      },
      win = {
        input = {
          keys = {
            -- <Esc><Esc> で normal mode に入るクセで閉じてしまわないよう、normal の <Esc> は無効にする
            -- (閉じるのは normal の q / insert の <C-c>)
            ["<Esc>"] = { "noop", mode = "n" },
            ["<C-g>"] = { "toggle_ignored", mode = { "i", "n" } },
            -- 以下は旧 fzf-lua のキーバインドを踏襲
            -- (<C-n>/<C-p> の候補移動は snacks の既定のまま使う)
            ["<C-s>"] = { "cycle_sort", mode = { "i", "n" } },
            ["<C-l>"] = { "list_bottom", mode = { "i", "n" } },
            ["<C-h>"] = { "list_top", mode = { "i", "n" } },
            ["<C-a>"] = { "select_all", mode = { "i", "n" } },
            ["<C-d>"] = { "deselect_all", mode = "i" },
            ["<C-y>"] = { "toggle_all", mode = { "i", "n" } },
            ["<C-u>"] = { "<C-u>", mode = "i", expr = true, desc = "delete to line start" },
            -- <C-f>/<C-b> は insert mode ではプレビューのスクロール (snacks の既定と同じ)
            ["<C-f>"] = { "preview_scroll_down", mode = "i" },
            ["<C-b>"] = { "preview_scroll_up", mode = "i" },
            -- normal mode (<Esc> で入る) では Vim と同じ感覚で候補リストを移動する (j/k/gg/G は既定で使える)。
            -- 同じキーをモード別に割り当てるため、テーブルのキーは名前にして lhs を先頭に書く
            normal_scroll_down = { "<C-d>", "list_scroll_down", mode = "n", desc = "list_scroll_down" },
            normal_scroll_up = { "<C-u>", "list_scroll_up", mode = "n", desc = "list_scroll_up" },
            normal_page_down = { "<C-f>", "list_page_down", mode = "n", desc = "list_page_down" },
            normal_page_up = { "<C-b>", "list_page_up", mode = "n", desc = "list_page_up" },
            ["H"] = "list_screen_top",
            ["M"] = "list_screen_middle",
            ["L"] = "list_screen_bottom",
            ["zt"] = "list_scroll_top",
            ["zz"] = "list_scroll_center",
            ["zb"] = "list_scroll_bottom",
            ["s"] = { "flash", mode = "n" },
            ["<A-s>"] = { "flash", mode = { "i", "n" } },
            ["<C-q>"] = { "qflist", mode = { "i", "n" } },
            ["<C-S-q>"] = { "loclist", mode = { "i", "n" } },
          },
        },
        -- リスト側にフォーカスがあるときも同じ操作にする
        list = {
          keys = {
            ["<Esc>"] = "noop",
            ["<C-f>"] = "list_page_down",
            ["<C-b>"] = "list_page_up",
            ["H"] = "list_screen_top",
            ["M"] = "list_screen_middle",
            ["L"] = "list_screen_bottom",
          },
        },
        preview = {
          keys = {
            ["<Esc>"] = "noop",
          },
        },
      },
      sources = {
        files = {
          win = {
            input = {
              keys = {
                ["<C-p>"] = { "files_to_grep", mode = { "i", "n" } },
                ["<C-e>"] = { "edit_parent_dir", mode = { "i", "n" } },
              },
            },
          },
        },
        grep = {
          finder = function(opts, ctx)
            return require("config.snacks_path_grep").grep_finder(opts, ctx)
          end,
          win = {
            input = {
              keys = {
                ["<C-p>"] = { "grep_to_files", mode = { "i", "n" } },
                ["<A-g>"] = { "toggle_live", mode = { "i", "n" } }, -- grep 結果のあいまい検索に切替
              },
            },
          },
        },
      },
    },
    quickfile = { enabled = true },
    scope = { enabled = true },
    scratch = { enabled = true },
    zen = { enabled = true },

    -- 明示的に無効化するモジュール
    dashboard = { enabled = false },
    scroll = { enabled = false },
    statuscolumn = { enabled = false },
    terminal = { enabled = false },
    words = { enabled = false },
  }
end

function M.keys()
  return {
    -- =========================================================================
    -- Files & Buffers (既存 ;f* 体系を維持)
    -- =========================================================================
    { ";fb", function() Snacks.picker.buffers() end, desc = "Find buffers" },
    { ";ff", function() Snacks.picker.files() end, desc = "Find files" },
    { ";fe", function() Snacks.picker.files({ cwd = vim.fn.expand("%:p:h") }) end, desc = "Find files (current dir)" },
    { ";f.", function() Snacks.picker.files({ cwd = ".", args = { "--max-depth", "1" } }) end, desc = "Find files (shallow)" },
    { ";fh", function() Snacks.picker.recent() end, desc = "Find recent files" },
    {
      ";fp",
      function()
        local path = vim.fn.input("Find in dir: ", "", "dir")
        if path == "" then return end
        Snacks.picker.files({ cwd = path })
      end,
      desc = "Find files in custom directory",
    },

    -- =========================================================================
    -- Quickfix, Loclist, Lines & Misc Pickers
    -- =========================================================================
    { ";fqq", function() Snacks.picker.qflist() end, desc = "Quickfix list" },
    { ";fql", function() Snacks.picker.loclist() end, desc = "Location list" },
    { ";fll", function() Snacks.picker.grep_buffers() end, desc = "Find lines (all buffers)" },
    { ";flb", function() Snacks.picker.lines() end, desc = "Find lines (current buffer)" },
    { ";fr", function() Snacks.picker.resume() end, desc = "Resume last search" },
    { ";fm", function() Snacks.picker.colorschemes() end, desc = "Colorschemes" },
    { ";fcc", function() Snacks.picker.commands() end, desc = "Commands" },
    { ";fch", function() Snacks.picker.command_history() end, desc = "Command history" },
    { ";fk", function() Snacks.picker.keymaps() end, desc = "Keymaps" },
    { ";fu", function() Snacks.picker.undo() end, desc = "Undo history" },
    { ";fn", function() Snacks.picker.notifications() end, desc = "Notification history" },

    -- =========================================================================
    -- Grep (既存 ;g* 体系を維持)
    -- =========================================================================
    { ";gg", function() Snacks.picker.grep() end, mode = "n", desc = "Live grep" },
    -- 選択範囲は単語の一部でも一致させる (grep_word 既定の --word-regexp を外す)
    { ";gg", function() Snacks.picker.grep_word({ args = {} }) end, mode = "x", desc = "Grep visual selection" },
    { ";gw", function() Snacks.picker.grep_word() end, mode = { "n", "x" }, desc = "Grep word under cursor" },
    { ";ge", function() Snacks.picker.grep({ cwd = vim.fn.expand("%:p:h") }) end, desc = "Live grep (current dir)" },
    {
      ";gp",
      function()
        local path = vim.fn.input("Grep in dir: ", "", "dir")
        if path == "" then return end
        Snacks.picker.grep({ cwd = path })
      end,
      desc = "Grep in custom directory",
    },
    { ";fgp", ";gp", mode = "n", remap = true, desc = "Grep in custom directory" },

    -- =========================================================================
    -- Git (既存 ;g* Picker + Lazygit / Gitbrowse。vim-fugitive と競合しないよう棲み分け)
    -- =========================================================================
    { ";gf", function() Snacks.picker.git_files() end, desc = "Git files" },
    { ";gst", function() Snacks.picker.git_status() end, desc = "Git status" },
    { ";gcc", function() Snacks.picker.git_log() end, desc = "Git commits" },
    { ";gcb", function() Snacks.picker.git_log_file() end, desc = "Git buffer commits" },
    { ";gcl", function() Snacks.picker.git_log_line() end, desc = "Git log (current line)" },
    { ";gd", function() Snacks.picker.git_diff() end, desc = "Git diff (hunks)" },
    { ";gbr", function() Snacks.picker.git_branches() end, desc = "Git branches" },
    { ";gss", function() Snacks.picker.git_stash() end, desc = "Git stash" },
    { "<leader>gg", function() Snacks.lazygit() end, desc = "Lazygit" },
    { "<leader>glh", function() Snacks.lazygit.log_file() end, desc = "Lazygit current file history" },
    { "<leader>glg", function() Snacks.picker.git_log_line() end, desc = "Git log (current line)" },
    { "<leader>gb", function() Snacks.git.blame_line() end, desc = "Git blame line" },
    -- ブラウザは開かず URL のヤンクのみ行う (行番号はビジュアルモードのときだけ付ける)
    {
      "<leader>go",
      function()
        local visual = vim.fn.mode():find("[vV\22]") ~= nil
        Snacks.gitbrowse({
          notify = false,
          open = function(url)
            if not visual then
              url = url:gsub("#[Ll][%w-]*$", "")
            end
            vim.fn.setreg("+", url)
            vim.fn.setreg('"', url)
            Snacks.notify("Yanked " .. url, { title = "Git Browse" })
          end,
        })
      end,
      mode = { "n", "v" },
      desc = "Yank Git URL",
    },

    -- =========================================================================
    -- LSP Pickers (既存 ;l* 体系を維持)
    -- =========================================================================
    { ";lr", function() Snacks.picker.lsp_references() end, desc = "LSP references" },
    { ";ld", function() Snacks.picker.lsp_definitions() end, desc = "LSP definitions" },
    { ";ls", function() Snacks.picker.lsp_symbols() end, desc = "LSP document symbols" },
    { ";li", function() Snacks.picker.lsp_implementations() end, desc = "LSP implementations" },
    { ";lws", function() Snacks.picker.lsp_workspace_symbols() end, desc = "LSP workspace symbols" },
    { ";lgb", function() Snacks.picker.diagnostics_buffer() end, desc = "LSP diagnostics (buffer)" },
    { ";lgg", function() Snacks.picker.diagnostics() end, desc = "LSP diagnostics (workspace)" },

    -- =========================================================================
    -- Explorer / Undo (旧 neo-tree / undotree キーを維持)
    -- =========================================================================
    { "<C-e><C-e>", function() Snacks.explorer() end, desc = "Toggle file explorer" },
    { "<C-e><C-f>", function() Snacks.explorer.reveal() end, desc = "Reveal current file in explorer" },
    { "<C-e><C-u>", function() Snacks.picker.undo() end, desc = "Undo history" },

    -- =========================================================================
    -- Buffer / Zoom / Notifier / Scratch (旧 vim-bufkill / vim-maximizer / junkfile 置換)
    -- =========================================================================
    { "<leader>cc", function() Snacks.bufdelete() end, desc = "Delete buffer (keep window)" },
    { "so", function() Snacks.zen.zoom() end, mode = { "n", "x" }, desc = "Toggle window zoom" },
    { "<leader>sn", function() Snacks.picker.notifications() end, desc = "Notification history" },
    -- scratch は :Scratch [ft] / :ScratchSelect で開く (<leader>j は flash の行ジャンプで使用)

    -- =========================================================================
    -- 複数ファイルパス挿入 (旧 fzf-lua の <C-o><C-p> を移植)
    -- =========================================================================
    {
      "<C-o><C-p>",
      function()
        require("config.snacks_custom").insert_file_paths()
      end,
      mode = { "i", "v" },
      desc = "Insert multiple file paths",
    },
  }
end

function M.init()
  local function open_scratch(opts)
    Snacks.scratch({ ft = opts.args ~= "" and opts.args or nil })
  end
  vim.api.nvim_create_user_command("Scratch", open_scratch,
    { nargs = "?", complete = "filetype", desc = "Toggle scratch buffer" })
  vim.api.nvim_create_user_command("ScratchSelect", function()
    Snacks.scratch.select()
  end, { desc = "Select scratch buffer" })
  -- 旧 junkfile.vim 互換コマンド
  vim.api.nvim_create_user_command("JunkfileOpen", open_scratch,
    { nargs = "?", complete = "filetype", desc = "Open scratch buffer (JunkfileOpen compat)" })
end

return M

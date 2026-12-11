-- GitHub Copilot の認証情報（認証ファイルまたは環境変数）の有無を判定する。
-- ライセンスのない環境で自動起動・ライセンス確認プロンプトが出るのを防ぐため、
-- 認証がない場合は InsertEnter での自動起動と copilot_ls の有効化をスキップする。
-- 初回に利用したい場合は `:Copilot auth` を実行すると手動ロード＆認証でき、次回から自動起動する。
local function has_copilot_auth()
  if (vim.env.GITHUB_COPILOT_TOKEN and vim.env.GITHUB_COPILOT_TOKEN ~= "")
      or (vim.env.GH_COPILOT_TOKEN and vim.env.GH_COPILOT_TOKEN ~= "") then
    return true
  end

  local paths = {}
  if vim.fn.has("win32") == 1 then
    local localappdata = vim.env.LOCALAPPDATA
    if localappdata and localappdata ~= "" then
      table.insert(paths, localappdata .. "\\github-copilot\\apps.json")
      table.insert(paths, localappdata .. "\\github-copilot\\hosts.json")
    end
  end

  local xdg_config = (vim.env.XDG_CONFIG_HOME and vim.env.XDG_CONFIG_HOME ~= "")
      and vim.env.XDG_CONFIG_HOME
      or vim.fn.expand("~/.config")
  table.insert(paths, xdg_config .. "/github-copilot/apps.json")
  table.insert(paths, xdg_config .. "/github-copilot/hosts.json")

  for _, path in ipairs(paths) do
    if vim.fn.filereadable(path) == 1 then
      return true
    end
  end
  return false
end

local copilot_authed = has_copilot_auth()

return {
  -- Copilot LSP: NES (Next Edit Suggestion) 機能を提供
  {
    "copilotlsp-nvim/copilot-lsp",
    lazy = true,
    enabled = copilot_authed,
    event = "InsertEnter",
    init = function()
      -- NES (Next Edit Suggestion) のデバウンス時間（ミリ秒）
      -- カーソル移動後、サジェストが表示されるまでの待機時間
      vim.g.copilot_nes_debounce = 500

      -- Copilot LSP サーバーを有効化
      -- これにより NES 機能が利用可能になる
      vim.lsp.enable("copilot_ls")

      -- Normal mode: Tab で NES サジェストを適用
      -- 1回目の Tab: サジェストの開始位置にジャンプ
      -- 2回目の Tab（開始位置にいる場合）: サジェストを適用して終了位置にジャンプ
      vim.keymap.set("n", "<tab>", function()
        local bufnr = vim.api.nvim_get_current_buf()
        if vim.b[bufnr].nes_state then
          local nes = require("copilot-lsp.nes")
          local _ = nes.walk_cursor_start_edit()
              or (nes.apply_pending_nes() and nes.walk_cursor_end_edit())
          return nil
        else
          -- ターミナルが TAB と <C-i> を区別できない問題を回避
          return "<C-i>"
        end
      end, { desc = "Accept Copilot NES suggestion", expr = true })

      -- Normal mode: Esc Esc で NES サジェストをキャンセル + 検索ハイライト消去
      -- keymaps.lua の <Esc><Esc> をオーバーライドして NES クリアを追加
      -- 注意: 単一 <Esc> をマップすると <Esc><Esc> と競合して timeoutlen 分の遅延が発生するため、
      --       <Esc><Esc> にまとめている
      vim.keymap.set("n", "<esc><esc>", function()
        local bufnr = vim.api.nvim_get_current_buf()
        if vim.b[bufnr].nes_state then
          require("copilot-lsp.nes").clear()
        end
        vim.cmd("nohlsearch")
      end, { desc = "Clear NES and search highlight" })

      -- Insert mode: Esc で NES サジェストをキャンセルしてノーマルモードへ
      vim.keymap.set("i", "<esc>", function()
        local bufnr = vim.api.nvim_get_current_buf()
        if vim.b[bufnr].nes_state then
          require("copilot-lsp.nes").clear()
        end
        return "<esc>"
      end, { expr = true, desc = "Clear NES and exit insert mode" })
    end,
    config = function()
      -- copilot-lsp 固有の設定
      require('copilot-lsp').setup({
        nes = {
          -- カーソル移動後にサジェストをクリアするまでの移動回数の閾値
          -- 高い値にするとカーソル移動してもサジェストが残りやすくなる
          move_count_threshold = 5,
        }
      })
    end,
  },
  {
    'zbirenbaum/copilot.lua',
    lazy = true,
    enabled = true,
    -- 未認証環境でも `:Copilot auth` で手動起動できるように cmd を常に登録し、
    -- InsertEnter での自動起動は認証済み環境のみに限定する
    cmd = "Copilot",
    event = copilot_authed and "InsertEnter" or nil,
    dependencies = copilot_authed and {
      "copilotlsp-nvim/copilot-lsp", -- NES 機能のために必要
    } or nil,
    config = function()
      local ok_proxy, proxy = pcall(require, "config.proxy")
      if ok_proxy and proxy.url then
        vim.g.copilot_proxy = proxy.url
      end

      -- ハイライト設定（github/copilot.vim から移行）
      require("copilot").setup({
        panel = {
          enabled = true,
          auto_refresh = true,
          keymap = {
            jump_prev = "[[",
            jump_next = "]]",
            accept = "<CR>",
            refresh = "gr",
            open = "<M-CR>"
          },
          layout = {
            position = "bottom",
            ratio = 0.4
          }
        },
        suggestion = {
          enabled = true,
          auto_trigger = true,
          hide_during_completion = true,
          debounce = 15,
          trigger_on_accept = true,
          keymap = {
            accept = "<C-j>",
            -- accept_word は copilot 組み込みではなく自前マップ（下記参照）。
            -- 組み込みだとサジェスト非表示時に Vim デフォルトの「直前の単語削除」へ
            -- フォールスルーして文字が消えてしまうため、false にして自前で吸収する。
            accept_word = false,
            accept_line = "<C-l>",
            next = "<M-]>", -- blink.cmp の <C-f> (ドキュメントスクロール) との競合を回避
            dismiss = "<C-]>",
            toggle_auto_trigger = false,
          }
        },
        nes = {
          enabled = false, -- copilot-lsp 側で手動管理（有効にする場合は copilot-lsp が必要）
          auto_trigger = true,
          keymap = {
            accept_and_goto = false, -- Tab で手動処理（copilot-lsp.nes 経由）
            accept = false,
            dismiss = false, -- Esc で手動処理（copilot-lsp.nes.clear 経由）
          },
        },
        filetypes = {
          -- github/copilot.vim の設定を移行
          csv = false,
          env = false,
          yaml = true,
          markdown = true,
          help = false,
          gitcommit = true,
          gitrebase = false,
          hgcommit = false,
          svn = false,
          cvs = false,
          ["*"] = true,
        },
        -- バッファ単位のアタッチ制御（全 filetype に対して巨大ファイルを確実に除外）
        should_attach = function(bufnr, bufname)
          if not vim.bo[bufnr].buflisted or vim.bo[bufnr].buftype ~= "" then
            return false
          end
          local file_size = vim.fn.getfsize(bufname)
          if file_size > 100000 or file_size == -2 then
            return false
          end
          return true
        end,
        -- v3 以降はネイティブバイナリ (server.type = "binary") がデフォルト。
        -- musl Linux 等で Node.js モードを使う場合のみ server = { type = "nodejs" } を指定する。
        server_opts_overrides = {}
      })

      -- <C-w> は Copilot のサジェストが表示されているときだけ accept_word。
      -- 表示されていないときは no-op（Vim デフォルトの「直前の単語削除」を抑止）。
      vim.keymap.set("i", "<C-w>", function()
        local ok, suggestion = pcall(require, "copilot.suggestion")
        if ok and suggestion.is_visible() then
          suggestion.accept_word()
        end
      end, { desc = "Accept Copilot word (no-op if no suggestion)" })
    end,
    keys = {
      {
        "cp",
        function()
          require("copilot.panel").open()
        end,
        mode = "n",
        silent = true,
        desc = "Open Copilot panel"
      },
    }
  },
}

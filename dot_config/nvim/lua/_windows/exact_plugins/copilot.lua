-- Copilot を使える環境 (サインイン済みで契約が有効) でのみ自動起動する。判定は copilot_env.lua を参照。
-- 使い始めるときは `:Copilot auth` でサインインすれば、次回起動時に判定されて自動で有効になる。
local copilot_env = require("config.copilot_env")

return {
  {
    'zbirenbaum/copilot.lua',
    lazy = true,
    enabled = true,
    cmd = "Copilot",
    event = copilot_env.enabled and "InsertEnter" or nil,
    init = copilot_env.setup,
    config = function()
      copilot_env.on_load()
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
            accept_word = false,
            accept_line = "<C-l>",
            next = "<M-]>", -- blink.cmp の <C-f> (ドキュメントスクロール) との競合を回避
            dismiss = "<C-]>",
            toggle_auto_trigger = false,
          }
        },
        filetypes = {
          -- github/copilot.vim の設定を移行
          csv = false,
          tsv = false,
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
        -- v3 以降はネイティブバイナリ (server.type = "binary") がデフォルト
        -- mason で入れた language server を使う (なければ copilot.lua が自動で取得する)
        server = { custom_server_filepath = copilot_env.server_path() },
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

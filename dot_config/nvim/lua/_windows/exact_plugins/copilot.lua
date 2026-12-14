-- GitHub Copilot の認証情報（認証ファイルまたは環境変数）の有無を判定する。
-- ライセンスのない環境で自動起動・ライセンス確認プロンプトが出るのを防ぐため、
-- 認証がない場合は InsertEnter での自動起動をスキップする。
-- 初回に利用したい場合は `:Copilot auth` を実行すると手動ロード＆認証でき、次回から自動起動する。
local function has_copilot_auth()
  if (vim.env.GITHUB_COPILOT_TOKEN and vim.env.GITHUB_COPILOT_TOKEN ~= "")
      or (vim.env.GH_COPILOT_TOKEN and vim.env.GH_COPILOT_TOKEN ~= "") then
    return true
  end

  local paths = {}
  local localappdata = vim.env.LOCALAPPDATA
  if localappdata and localappdata ~= "" then
    table.insert(paths, localappdata .. "\\github-copilot\\apps.json")
    table.insert(paths, localappdata .. "\\github-copilot\\hosts.json")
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
  {
    'zbirenbaum/copilot.lua',
    lazy = true,
    enabled = true,
    cmd = "Copilot",
    event = copilot_authed and "InsertEnter" or nil,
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

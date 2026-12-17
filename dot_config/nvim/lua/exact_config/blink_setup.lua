-- blink.cmp 共通設定 (Unix / Windows 共通)
local M = {}

function M.opts()
  return {
    -- snacks.picker 入力欄などのプロンプト/特殊バッファでは無効化 (Tab 選択との競合防止)
    -- ただし codecompanion / CopilotChat のチャットバッファでは有効を維持
    enabled = function()
      local bt = vim.bo.buftype
      local ft = vim.bo.filetype
      if ft == "snacks_picker_input" or ft == "snacks_input" or ft == "DressingInput" then
        return false
      end
      if bt == "prompt" then
        return false
      end
      if bt == "nofile" then
        if ft == "codecompanion" or ft == "copilot-chat" or vim.api.nvim_buf_get_name(0):match("copilot%-") then
          return true
        end
        return false
      end
      return vim.b.completion ~= false
    end,

    keymap = {
      preset = "default",
      ["<Tab>"] = { "select_next", "snippet_forward", "fallback" },
      ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
      ["<C-y>"] = { "select_and_accept", "fallback" },
      -- 候補を選択中 (Tab 等) なら確定、未選択なら通常の改行
      -- auto_insert はプレビュー挿入のみで accept しないため、UltiSnips (blink.compat) は
      -- accept を経由しないと展開されない。<CR> でも accept させて <C-y> と挙動を揃える
      ["<CR>"] = { "accept", "fallback" },
    },

    appearance = {
      nerd_font_variant = "mono",
    },

    completion = {
      menu = {
        -- vim-trailing-whitespace の ExtraWhitespace が補完メニューのパディング空白を赤くするのを防止
        winhighlight = "Normal:BlinkCmpMenu,FloatBorder:BlinkCmpMenuBorder,CursorLine:BlinkCmpMenuSelection,Search:None,ExtraWhitespace:None",
      },
      documentation = {
        auto_show = true,
        auto_show_delay_ms = 200,
        window = {
          winhighlight = "Normal:BlinkCmpDoc,FloatBorder:BlinkCmpDocBorder,EndOfBuffer:BlinkCmpDoc,Search:None,ExtraWhitespace:None",
        },
      },
      list = {
        selection = {
          preselect = false,
          auto_insert = true,
        },
      },
    },

    signature = {
      enabled = true,
    },

    cmdline = {
      enabled = true,
      keymap = {
        preset = "default",
        ["<Tab>"] = { "show_and_insert", "select_next" },
        ["<S-Tab>"] = { "select_prev", "fallback" },
        ["<C-y>"] = { "select_and_accept", "fallback" },
        ["<C-e>"] = { "cancel", "fallback" },
        -- keymaps.lua のコマンドラインパス挿入 (<C-p>: フルパス, <C-n>: ファイル名) を維持
        ["<C-p>"] = false,
        ["<C-n>"] = false,
      },
      completion = {
        menu = {
          auto_show = true,
        },
        list = {
          selection = {
            preselect = false,
            auto_insert = true,
          },
        },
      },
    },

    sources = {
      default = { "lsp", "path", "snippets", "ultisnips", "buffer" },
      per_filetype = {
        lua = { inherit_defaults = true, "lazydev" },
        codecompanion = { "codecompanion", "buffer", "path" },
      },
      providers = {
        lazydev = {
          name = "LazyDev",
          module = "lazydev.integrations.blink",
          score_offset = 100,
        },
        -- UltiSnips (自作 + vim-snippets) を cmp-nvim-ultisnips + blink.compat 経由で表示
        -- python3 が無く UltiSnips が読み込まれない環境では無効化する
        ultisnips = {
          -- blink.compat は name で nvim-cmp 側の登録名を引くので、登録名と一致させる
          name = "ultisnips",
          module = "blink.compat.source",
          enabled = function()
            return vim.g.did_plugin_ultisnips == 1
          end,
        },
      },
    },

    fuzzy = (function()
      local ok_proxy, proxy = pcall(require, "config.proxy")
      local prebuilt = {
        download = true,
        proxy = {
          from_env = true,
          url = ok_proxy and proxy.url or nil,
        },
      }
      local extra_curl_args = {}
      if ok_proxy and proxy.ca_bundle then
        table.insert(extra_curl_args, "--cacert")
        table.insert(extra_curl_args, proxy.ca_bundle)
      end
      if vim.fn.has("win32") == 1 then
        table.insert(extra_curl_args, "--ssl-no-revoke")
      end
      if #extra_curl_args > 0 then
        prebuilt.extra_curl_args = extra_curl_args
      end
      return {
        implementation = "prefer_rust_with_warning",
        prebuilt_binaries = prebuilt,
      }
    end)(),
  }
end

return M

-- blink.cmp 共通設定 (Unix / Windows 共通)
local M = {}

function M.opts()
  return {
    keymap = {
      preset = "default",
      ["<Tab>"] = {
        -- Copilot NES (Next Edit Suggestion) が表示中なら優先して適用
        function()
          local bufnr = vim.api.nvim_get_current_buf()
          if vim.b[bufnr].nes_state then
            local ok, nes = pcall(require, "copilot-lsp.nes")
            if ok then
              local applied = nes.walk_cursor_start_edit()
                  or (nes.apply_pending_nes() and nes.walk_cursor_end_edit())
              if applied then
                return true
              end
            end
          end
          return false
        end,
        "select_next",
        "snippet_forward",
        "fallback",
      },
      ["<S-Tab>"] = { "select_prev", "snippet_backward", "fallback" },
      ["<C-y>"] = { "select_and_accept", "fallback" },
    },

    appearance = {
      nerd_font_variant = "mono",
    },

    completion = {
      documentation = {
        auto_show = true,
        auto_show_delay_ms = 200,
      },
      list = {
        selection = {
          preselect = true,
          auto_insert = false,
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
            auto_insert = false,
          },
        },
      },
    },

    sources = {
      default = { "lsp", "path", "snippets", "buffer" },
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
      },
    },

    fuzzy = {
      implementation = "prefer_rust_with_warning",
    },
  }
end

return M

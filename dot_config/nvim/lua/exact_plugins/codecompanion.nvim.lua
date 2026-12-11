return {
  {
    "olimorris/codecompanion.nvim",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "nvim-treesitter/nvim-treesitter",
    },
    lazy = true,
    enabled = true,
    cmd = {
      "CodeCompanion",
      "CodeCompanionChat",
      "CodeCompanionCmd",
      "CodeCompanionActions",
    },
    opts = {
      adapters = {
        opts = {
          language = "Japanese",
          -- allow_insecure = true,
          -- proxy = "socks5://127.0.0.1:9999",
          proxy = (function()
            local ok, p = pcall(require, "config.proxy")
            if ok and p.url then return p.url end
            return os.getenv("https_proxy") or os.getenv("http_proxy") or nil
          end)(),
        },
        azure_openai = function()
          return require("codecompanion.adapters").extend("azure_openai", {
            schema = {
              model = {
                default = "o3",
              },
            },
          })
        end,
      },
      strategies = {
        -- Change the default chat adapter
        chat = {
          adapter = "copilot",
          -- adapter = vim.env.AZURE_API_KEY and "azure_openai" or "copilot",
          keymaps = {
          },
          opts = {
            completion_provider = "blink", -- blink|cmp|coc|default
          },

          slash_commands = {
            ["file"] = {
              opts = {
                provider = "snacks",
                contains_code = true,
              },
            },
          },
        },

        inline = {
          adapter = "copilot",
        },
      },
      opts = {
        -- Set debug logging
        -- log_level = "DEBUG",
      },
    },

    keys = {
      { ";cI", ":CodeCompanion " },
      { ";cI", ":'<,'>CodeCompanion ",       mode = "x" },
      { ";cC", ":CodeCompanionChat<CR>" },
      { ";cP", ":CodeCompanionChat Add<CR>", mode = "x" },
      { ";c:", ":CodeCompanionCmd " },
      { ";cA", ":CodeCompanionActions<CR>" },
    }
  },
}

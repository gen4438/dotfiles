-- 補完エンジン: blink.cmp (Windows 環境)
return {
  {
    "saghen/blink.cmp",
    version = "1.*",
    event = { "InsertEnter", "CmdlineEnter" },
    dependencies = {
      "rafamadriz/friendly-snippets",
    },
    opts = function()
      return require("config.blink_setup").opts()
    end,
    opts_extend = { "sources.default" },
  },
}

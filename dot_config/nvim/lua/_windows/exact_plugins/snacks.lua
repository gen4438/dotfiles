-- snacks.nvim: Picker / Explorer / Lazygit / Notifier / QoL 統合 (Windows 環境)
return {
  {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    ---@type snacks.Config
    opts = function()
      return require("config.snacks_setup").opts()
    end,
    keys = function()
      return require("config.snacks_setup").keys()
    end,
    init = function()
      require("config.snacks_setup").init()
    end,
  },
}

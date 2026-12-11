-- flash.nvim: 高速画面内ジャンプ (vim-easymotion + quick-scope の置換)
return {
  {
    "folke/flash.nvim",
    event = "VeryLazy",
    ---@type Flash.Config
    opts = function()
      return require("config.flash_setup").opts()
    end,
    keys = function()
      return require("config.flash_setup").keys()
    end,
  },
}

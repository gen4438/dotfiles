-- 補完エンジン: blink.cmp (coc.nvim + nvim-cmp からの移行)
return {
  {
    "saghen/blink.cmp",
    version = "1.*",
    event = { "InsertEnter", "CmdlineEnter" },
    dependencies = {
      "rafamadriz/friendly-snippets",
      "quangnguyen30192/cmp-nvim-ultisnips",
    },
    opts = function()
      return require("config.blink_setup").opts()
    end,
    opts_extend = { "sources.default" },
  },
  -- nvim-cmp 用ソースを blink.cmp で使うための互換レイヤー
  {
    "saghen/blink.compat",
    version = "2.*",
    lazy = true,
    opts = {},
  },
  -- UltiSnips のスニペットを補完候補に出す (blink.compat 経由)
  {
    "quangnguyen30192/cmp-nvim-ultisnips",
    lazy = true,
    dependencies = { "saghen/blink.compat" },
  },
}

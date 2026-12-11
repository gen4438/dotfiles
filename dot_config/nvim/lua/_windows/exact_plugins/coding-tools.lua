-- コーディング支援ツール (Windows 環境: emmet-vim は emmet_language_server + blink.cmp へ移行)
return {
  -- snippets
  {
    'SirVer/ultisnips',
    enabled = true,
    lazy = true,
    dependencies = {
      'honza/vim-snippets',
    },
    cmd = {
      'UltiSnipsEdit',
      'SnacksSnippets',
      'FzfSnippets',
    },
    cond = function()
      return vim.fn.has('python3') == 1
    end,
    keys = {
      {
        ";fs",
        function()
          require("config.ultisnips_snacks").pick()
        end,
        mode = "n",
        desc = "Pick UltiSnips snippet",
      },
      { "<c-s>", mode = "i" },
    },
    init = function()
      vim.g.UltiSnipsSnippetDirectories = { vim.fn.stdpath("config") .. "/UltiSnips", 'UltiSnips' }
      vim.g.UltiSnipsExpandTrigger = "<c-s>"
    end,
    config = function()
      require("config.ultisnips_snacks").setup()
    end,
  },
  {
    'honza/vim-snippets',
    lazy = true,
    config = function()
      vim.g.ultisnips_python_style = "google"
    end,
  },
}

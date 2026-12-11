-- flash.nvim 共通設定 (Unix / Windows / VSCode 共通)
-- Normal の s (ウィンドウプレフィックス) および Visual の S (nvim-surround) との競合を回避
local M = {}

function M.opts()
  return {
    modes = {
      char = {
        enabled = true, -- quick-scope 代替: f/F/t/T の強化
      },
    },
  }
end

function M.keys()
  return {
    { "<leader>/", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash" },
    { "<leader>S", mode = { "n", "x", "o" }, function() require("flash").treesitter() end, desc = "Flash Treesitter" },
    { "r", mode = "o", function() require("flash").remote() end, desc = "Remote Flash" },
    { "R", mode = { "o", "x" }, function() require("flash").treesitter_search() end, desc = "Treesitter Search" },
    { "<C-s>", mode = { "c" }, function() require("flash").toggle() end, desc = "Toggle Flash Search" },
  }
end

return M

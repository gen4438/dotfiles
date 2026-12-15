-- flash.nvim 共通設定 (Unix / Windows / VSCode 共通)
-- Normal の s (ウィンドウプレフィックス) および Visual の S (nvim-surround) との競合を回避
local M = {}

function M.opts()
  return {
    modes = {
      char = {
        enabled = true, -- quick-scope 代替: f/F/t/T の強化
        -- `;` と `,` はプレフィックス (Picker / <leader>) として使うため除外
        -- (which-key のトリガー登録が flash の `;` マップでブロックされるのを防止)
        -- 代わりに `;;` / `,,` で f/F/t/T を繰り返す。flash 経由の f は Vim 本体に
        -- 検索文字が記録されず、素の `;` / `,` では繰り返せないため flash 側に割り当てる
        keys = { "f", "F", "t", "T", [";"] = ";;", [","] = ",," },
      },
    },
  }
end

-- 画面内の全単語へジャンプ (旧 easymotion-overwin-w)
-- 単語数はラベル 1 文字では足りないため、常に 2 文字ラベルで選択する
function M.jump_word()
  local Flash = require("flash")
  local function format(opts)
    return {
      { opts.match.label1, "FlashLabel" },
      { opts.match.label2, "FlashLabel" },
    }
  end

  Flash.jump({
    search = { mode = "search", max_length = 0 },
    label = { after = false, before = { 0, 0 }, uppercase = false, format = format },
    highlight = { matches = false },
    pattern = [[\<]],
    labeler = function(matches, state)
      local labels = state:labels()
      for i, match in ipairs(matches) do
        match.label1 = labels[math.floor((i - 1) / #labels) + 1]
        match.label2 = labels[(i - 1) % #labels + 1]
        match.label = match.label1 -- 上限 (26 * 26) を超えた分は nil = ラベルなし
      end
    end,
    action = function(match, state)
      state:hide()
      -- 2 文字目: 1 文字目が一致した候補だけに絞り込む
      Flash.jump({
        search = { max_length = 0 },
        label = {
          after = false,
          before = { 0, 0 },
          format = function(opts)
            return { { opts.match.label2, "FlashLabel" } }
          end,
        },
        highlight = { matches = false },
        matcher = function(win)
          return vim.tbl_filter(function(m)
            return m.label1 == match.label1 and m.win == win
          end, state.results)
        end,
        labeler = function(matches)
          for _, m in ipairs(matches) do
            m.label = m.label2
          end
        end,
      })
    end,
  })
end

-- カーソルより下 / 上の行の先頭 (最初の非空白文字) へジャンプ (旧 easymotion-j / k)
---@param down boolean
function M.jump_line(down)
  local range = ([[\%%%s%dl]]):format(down and ">" or "<", vim.fn.line("."))
  require("flash").jump({
    search = { mode = "search", max_length = 0, multi_window = false },
    label = { after = false, before = { 0, 0 } },
    highlight = { matches = false },
    pattern = range .. [[^\s*\zs\%(\S\|$\)]],
  })
end

function M.keys()
  return {
    { "<leader>w", mode = { "n", "x" }, M.jump_word, desc = "Flash word" },
    { "<leader>j", mode = { "n", "x" }, function() M.jump_line(true) end, desc = "Flash line down" },
    { "<leader>k", mode = { "n", "x" }, function() M.jump_line(false) end, desc = "Flash line up" },
    { "<leader>/", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash" },
    { "<leader>S", mode = { "n", "x", "o" }, function() require("flash").treesitter() end, desc = "Flash Treesitter" },
    { "r", mode = "o", function() require("flash").remote() end, desc = "Remote Flash" },
    { "R", mode = { "o", "x" }, function() require("flash").treesitter_search() end, desc = "Treesitter Search" },
    { "<C-s>", mode = { "c" }, function() require("flash").toggle() end, desc = "Toggle Flash Search" },
  }
end

return M

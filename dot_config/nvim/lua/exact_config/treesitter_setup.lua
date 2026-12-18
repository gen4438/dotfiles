-- treesitter 共通設定 (Unix / Windows 共通)
local M = {}

-- queries/markdown/textobjects.scm で使う directive を登録する。
-- リストや引用の中のコードブロックでは code_fence_content の終端が閉じフェンス行の途中になり、
-- 行選択すると閉じフェンスまで含まれるため、終端をその行の先頭に切り詰める
function M.register_directives()
  vim.treesitter.query.add_directive("trim-closing-fence!", function(match, _, _, directive, metadata)
    local id = directive[2]
    local nodes = match[id]
    local node = nodes and nodes[#nodes]
    if not node then
      return
    end
    local start_row, start_col, end_row, end_col = node:range()
    local closing = node:next_named_sibling()
    if end_col > 0 and end_row > start_row and closing and closing:start() == end_row then
      metadata[id] = metadata[id] or {}
      metadata[id].range = { start_row, start_col, end_row, 0 }
    end
  end, { force = true })
end

return M

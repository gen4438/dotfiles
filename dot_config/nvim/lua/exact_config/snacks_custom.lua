-- snacks.picker 向けカスタムユーティリティ (旧 fzf-lua カスタム機能の移植)
local M = {}

-- 相対パスを計算するヘルパー
local function to_relative_path(file, cwd)
  if not file or file == "" then
    return nil
  end
  local norm_file = vim.fs.normalize(file)
  local norm_cwd = vim.fs.normalize(cwd or vim.fn.getcwd())
  if norm_cwd:sub(-1) ~= "/" then
    norm_cwd = norm_cwd .. "/"
  end
  if norm_file:sub(1, #norm_cwd) == norm_cwd then
    return norm_file:sub(#norm_cwd + 1)
  end
  return vim.fn.fnamemodify(file, ":.")
end

-- <C-o><C-p>: Insert / Visual モードから複数ファイルパスを選択してカーソル位置へ挿入
function M.insert_file_paths()
  local mode = vim.fn.mode()
  local was_insert = mode == "i" or mode == "ic" or mode == "ix"
  local cur_buf = vim.api.nvim_get_current_buf()
  local cur_win = vim.api.nvim_get_current_win()
  local cursor = vim.api.nvim_win_get_cursor(cur_win)
  local line = vim.api.nvim_buf_get_lines(cur_buf, cursor[1] - 1, cursor[1], false)[1] or ""
  local cwd = vim.fn.getcwd()

  local function return_to_insert(at_eol)
    if was_insert then
      vim.schedule(function()
        vim.cmd(at_eol and "startinsert!" or "startinsert")
      end)
    end
  end

  if was_insert then
    vim.cmd("stopinsert")
  end

  vim.schedule(function()
    Snacks.picker.files({
      cwd = cwd,
      title = "パス挿入 (TAB: 複数選択, Ctrl-G: gitignore切替)",
      win = {
        input = {
          keys = {
            ["<C-g>"] = { "toggle_ignored", mode = { "i", "n" } },
          },
        },
      },
      confirm = function(picker)
        local selected = picker:selected({ fallback = true })
        local picker_cwd = picker:cwd() or cwd
        picker:close()

        if not selected or #selected == 0 then
          return_to_insert(false)
          return
        end

        local paths = {}
        for _, item in ipairs(selected) do
          local rel = to_relative_path(item.file or item.text, picker_cwd)
          if rel and rel ~= "" then
            table.insert(paths, rel)
          end
        end

        if #paths == 0 then
          return_to_insert(false)
          return
        end

        vim.schedule(function()
          if not vim.api.nvim_win_is_valid(cur_win) or not vim.api.nvim_buf_is_valid(cur_buf) then
            return
          end
          vim.api.nvim_set_current_win(cur_win)

          -- カーソル位置の単語断片を置換して挿入
          local col = cursor[2] + 1
          local word_pattern = "[^%s\"']*"
          local before = col > 1 and line:sub(1, col - 1):reverse():match(word_pattern):reverse() or ""
          local after = line:sub(col):match(word_pattern) or ""
          if #before == 0 and #after == 0 and #line > col then
            col = col + 1
            after = line:sub(col):match(word_pattern) or ""
          end

          local replace_at = col - #before
          local before_path = replace_at > 1 and line:sub(1, replace_at - 1) or ""
          local rest_of_line = #line >= (col + #after) and line:sub(col + #after) or ""

          local new_line = before_path .. paths[1] .. rest_of_line
          vim.api.nvim_buf_set_lines(cur_buf, cursor[1] - 1, cursor[1], false, { new_line })

          if #paths > 1 then
            local additional_lines = {}
            for i = 2, #paths do
              table.insert(additional_lines, paths[i])
            end
            vim.api.nvim_buf_set_lines(cur_buf, cursor[1], cursor[1], false, additional_lines)
            local last_line = paths[#paths]
            local last_col = math.max(0, #last_line - 1)
            vim.api.nvim_win_set_cursor(cur_win, { cursor[1] + #additional_lines, last_col })
            return_to_insert(true)
          else
            local insert_end = #before_path + #paths[1]
            local at_eol = rest_of_line == ""
            local max_col = math.max(0, #new_line - 1)
            local target_col = at_eol and max_col or math.max(0, math.min(insert_end, max_col))
            vim.api.nvim_win_set_cursor(cur_win, { cursor[1], target_col })
            return_to_insert(at_eol)
          end
        end)
      end,
      on_close = function()
        -- キャンセル時も何もせず終了
      end,
    })
  end)
end

-- CopilotChat の保存済み履歴を Snacks.picker で検索 (外部 jq 不要でクロスプラットフォーム対応)
function M.copilot_chat_history()
  local history_path = vim.fs.joinpath(vim.fn.stdpath("data"), "copilotchat_history")
  if vim.fn.isdirectory(history_path) == 0 then
    vim.notify("No chat history directory found: " .. history_path, vim.log.levels.WARN)
    return
  end

  local files = vim.fn.globpath(history_path, "*.json", false, true)
  table.sort(files, function(a, b) return a > b end)

  local items = {}
  for _, filepath in ipairs(files) do
    local fname = vim.fn.fnamemodify(filepath, ":t")
    local ok_read, lines = pcall(vim.fn.readfile, filepath)
    if ok_read and lines then
      local ok_json, decoded = pcall(vim.json.decode, table.concat(lines, "\n"))
      if ok_json and type(decoded) == "table" then
        local preview_lines = {}
        for _, msg in ipairs(decoded) do
          if type(msg) == "table" and msg.role and msg.content then
            table.insert(preview_lines, "[" .. tostring(msg.role) .. "]")
            for _, l in ipairs(vim.split(tostring(msg.content), "\n", { plain = true })) do
              table.insert(preview_lines, l)
            end
            table.insert(preview_lines, "")
          end
        end
        local preview_text = table.concat(preview_lines, "\n")

        for _, msg in ipairs(decoded) do
          if type(msg) == "table" and msg.role and msg.content then
            local summary = tostring(msg.content):gsub("[\r\n]+", " ")
            table.insert(items, {
              text = string.format("[%s] %s: %s", fname, tostring(msg.role), summary),
              file = filepath,
              preview = {
                text = preview_text,
                ft = "markdown",
              },
            })
          end
        end
      end
    end
  end

  if #items == 0 then
    vim.notify("No saved CopilotChat messages found", vim.log.levels.INFO)
    return
  end

  Snacks.picker.pick({
    title = "Copilot History",
    items = items,
    format = "text",
    preview = "preview",
    confirm = function(picker, item)
      picker:close()
      if item and item.file then
        vim.cmd("edit " .. vim.fn.fnameescape(item.file))
      end
    end,
  })
end

return M

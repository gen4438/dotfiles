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

-- パス → 行 → 列 → 元の順 で比較する
local function compare_path(a, b)
  local a_key, b_key = a.file or a.text or "", b.file or b.text or ""
  if a_key ~= b_key then
    return a_key < b_key
  end
  local a_pos, b_pos = a.pos or { 0, 0 }, b.pos or { 0, 0 }
  if a_pos[1] ~= b_pos[1] then
    return a_pos[1] < b_pos[1]
  end
  if a_pos[2] ~= b_pos[2] then
    return a_pos[2] < b_pos[2]
  end
  return a.idx < b.idx
end

-- ファイルの更新日時が新しい順 → パス順 で比較する関数を作る
-- stat の結果は関数ごとにキャッシュし、切り替えるたびに取り直す
local function new_compare_time()
  local cache = {}
  local function mtime(item)
    local path = Snacks.picker.util.path(item)
    if not path then
      return 0
    end
    if not cache[path] then
      local stat = vim.uv.fs_stat(path)
      cache[path] = stat and (stat.mtime.sec + stat.mtime.nsec / 1e9) or 0
    end
    return cache[path]
  end
  return function(a, b)
    local a_time, b_time = mtime(a), mtime(b)
    if a_time ~= b_time then
      return a_time > b_time
    end
    return compare_path(a, b)
  end
end

-- <C-s> で切り替える順番。name は picker.toggles にも登録してあり、有効な間タイトルに表示される
local sort_modes = {
  { name = "sort_path", new = function() return compare_path end },
  { name = "sort_time", new = new_compare_time },
  { name = "sort_none", new = function() return require("snacks.picker.sort").idx() end },
}

-- ソート順を 既定 (スコア順) → パス順 → 更新日時順 → 元の順 (ソートなし) → 既定 と切り替える
function M.cycle_sort(picker)
  local opts = picker.opts
  if opts.tree then
    return -- explorer などのツリー表示は並び替えると壊れる
  end
  if not picker.default_sort then
    picker.default_sort = { cmp = picker.sort, sort_empty = opts.matcher.sort_empty }
  end

  local current = 0
  for i, mode in ipairs(sort_modes) do
    if opts[mode.name] then
      current = i
    end
    opts[mode.name] = false
  end

  local cmp, sort_empty = picker.default_sort.cmp, picker.default_sort.sort_empty
  local mode = sort_modes[current + 1]
  if mode then
    opts[mode.name] = true
    cmp, sort_empty = mode.new(), true
  end

  picker.sort = cmp
  picker.list.topk.cmp = cmp -- 公開 API がないため、リストが保持する比較関数も直接差し替える
  opts.matcher.sort_empty = sort_empty
  picker:update_titles()
  picker:find({ refresh = true })
end

-- 全選択を解除 (fzf の deselect-all)
function M.deselect_all(picker)
  picker.list:set_selected()
end

-- 選択状態を反転 (fzf の toggle-all)
function M.toggle_all(picker)
  picker.list:set_selected(vim.tbl_filter(function(item)
    return not picker.list:is_selected(item)
  end, picker:items()))
end

-- 入力中のパス断片を「実在するディレクトリ部分 (入力どおりの表記)」と「残りの検索語」に分ける
-- 例: "src/fo" → "src/", "fo" / "~/.config/nv" → "~/.config/", "nv" / "fo" → "", "fo"
local function split_path_prefix(word, cwd)
  if word == "~" or word == "." or word == ".." then
    word = word .. "/"
  end
  local prefix = word:match("^.*/") or ""
  while prefix ~= "" do
    local dir = vim.fs.normalize(prefix) -- ~ と環境変数を展開する
    if not (dir:match("^/") or dir:match("^%a:")) then
      dir = vim.fs.normalize(cwd .. "/" .. dir)
    end
    if vim.fn.isdirectory(dir) == 1 then
      return prefix, word:sub(#prefix + 1), dir
    end
    prefix = prefix:sub(1, -2):match("^.*/") or ""
  end
  return "", word, cwd
end

-- dir 直下に name で始まるエントリがあるか
local function has_entry(dir, name)
  local ignorecase = vim.o.fileignorecase
  name = ignorecase and name:lower() or name
  for entry in vim.fs.dir(dir) do
    entry = ignorecase and entry:lower() or entry
    if vim.startswith(entry, name) then
      return true
    end
  end
  return false
end

-- カーソル直前の入力からパス補完の対象を求める
local function path_at_cursor(before_cursor, cwd)
  local function parse(word)
    local prefix, query, dir = split_path_prefix(word, cwd)
    return { word = word, prefix = prefix, query = query, dir = dir }
  end

  -- "~/documents/hoge fu" のように空白を含むパスは、どこからがパスか文字だけでは決められない。
  -- 長い範囲から順に試し、実在するパスの途中になっているものだけを採用する
  local start = 1
  while start do
    local word = before_cursor:sub(start)
    if word:find("^%S.*%s") then
      local target = parse(word)
      local prefix, query = target.prefix, target.query
      local is_path
      if query:find("/", 1, true) then
        is_path = false -- 途中のディレクトリが存在しない
      elseif query:find("%s") then
        is_path = (prefix ~= "" or not query:find("%s$")) and has_entry(target.dir, query)
      else
        is_path = true -- 空白はディレクトリ名の側にあり、そのディレクトリは実在する
      end
      if is_path then
        return target
      end
    end
    local delimiter = before_cursor:find("[%s\"'`%(%[{<=,:;]", start)
    start = delimiter and delimiter + 1
  end

  local word = before_cursor:match("[^%s\"'`]*$")
  local target = parse(word)
  if target.prefix == "" then
    -- "foo(src/fo" や "key=src/fo" のように記号に続く場合は、記号の後ろだけを対象にする
    word = word:match("[^%(%[{<=,:;]*$")
    target = parse(word)
  end
  return target
end

-- 入力欄の文字列をパスとして解釈し、ディレクトリ部分を検索場所、残りを検索語にする filter.transform を作る
-- ディレクトリ部分が書き換えられたら true を返し、新しい場所で候補を取り直させる
local function new_path_filter(base_cwd)
  local current_prefix, wants_hidden, hidden_by_filter
  return function(picker, filter)
    local prefix, query, dir = split_path_prefix(filter.pattern, base_cwd)
    filter.pattern = query
    local refresh = false

    if prefix ~= current_prefix then
      current_prefix = prefix
      picker:set_cwd(dir)
      picker.opts.path_prefix = prefix
      refresh = true
    end

    -- 検索語が "." で始まる間は隠しファイルも出す (手動で切り替えた状態は変えない)
    local wants = query:find("^%.") ~= nil
    if wants ~= (wants_hidden or false) then
      wants_hidden = wants
      if wants then
        hidden_by_filter = not picker.opts.hidden
        picker.opts.hidden = true
      elseif hidden_by_filter then
        picker.opts.hidden = false
      end
      refresh = true
    end
    return refresh
  end
end

-- <C-o><C-p>: Insert / Visual モードから複数ファイルパスを選択してカーソル位置へ挿入
-- 入力済みのパスは検索欄の初期値になり、ディレクトリ部分も含めて書き換えられる
function M.insert_file_paths()
  local mode = vim.fn.mode()
  local was_insert = mode == "i" or mode == "ic" or mode == "ix"
  local cur_buf = vim.api.nvim_get_current_buf()
  local cur_win = vim.api.nvim_get_current_win()
  local cursor = vim.api.nvim_win_get_cursor(cur_win)
  local line = vim.api.nvim_buf_get_lines(cur_buf, cursor[1] - 1, cursor[1], false)[1] or ""
  local before_cursor, after_cursor = line:sub(1, cursor[2]), line:sub(cursor[2] + 1)
  local cwd = vim.fn.getcwd()
  local target = path_at_cursor(before_cursor, cwd)

  local function return_to_insert(at_eol)
    if was_insert then
      vim.schedule(function()
        vim.cmd(at_eol and "startinsert!" or "startinsert")
      end)
    end
  end

  -- 何も挿入しなかったとき、元のカーソル位置で入力を再開する
  local function resume_insert()
    if not was_insert then
      return
    end
    vim.schedule(function()
      -- quickfix へ送るなど、別のウィンドウへ移った場合は何もしない
      if vim.api.nvim_get_current_win() ~= cur_win or vim.api.nvim_win_get_buf(cur_win) ~= cur_buf then
        return
      end
      vim.api.nvim_win_set_cursor(cur_win, cursor)
      vim.cmd(cursor[2] >= #line and "startinsert!" or "startinsert")
    end)
  end

  if was_insert then
    vim.cmd("stopinsert")
  end

  local has_fd = vim.fn.executable("fd") == 1 or vim.fn.executable("fdfind") == 1
  local confirmed = false

  vim.schedule(function()
    Snacks.picker.files({
      cwd = target.dir,
      pattern = target.word,
      filter = { transform = new_path_filter(cwd) },
      -- 検索場所を変えながら複数選択できるよう、候補ごとに入力欄のディレクトリ表記を覚えておく
      transform = function(item, ctx)
        item.path_prefix = ctx.picker.opts.path_prefix
        item.key = item.path_prefix .. item.text -- 別の場所にある同名ファイルを別の候補として選択できるようにする
      end,
      args = has_fd and { "--type", "d" } or nil, -- ディレクトリも候補に含める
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
        confirmed = true
        picker:close()

        if not selected or #selected == 0 then
          resume_insert()
          return
        end

        local paths = {}
        for _, item in ipairs(selected) do
          local rel = to_relative_path(item.file or item.text, item.cwd)
          if rel and rel ~= "" then
            if item.file and item.file:find("/$") and not rel:find("/$") then
              rel = rel .. "/"
            end
            table.insert(paths, (item.path_prefix or "") .. rel)
          end
        end

        if #paths == 0 then
          resume_insert()
          return
        end

        vim.schedule(function()
          if not vim.api.nvim_win_is_valid(cur_win) or not vim.api.nvim_buf_is_valid(cur_buf) then
            return
          end
          vim.api.nvim_set_current_win(cur_win)

          -- 入力中の断片を選択したパスで置き換える
          -- 断片の途中にカーソルがある場合は後ろの続きも置き換え、閉じ括弧などの記号は残す
          local before_path = before_cursor:sub(1, #before_cursor - #target.word)
          local rest_of_line = after_cursor
          if target.word ~= "" or not was_insert then
            rest_of_line = after_cursor:gsub("^[%w_%-%./]+", "")
          end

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
        if not confirmed then
          resume_insert()
        end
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

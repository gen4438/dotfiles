-- snacks.picker: ファイル検索 (パス条件) と live grep (本文条件) を <C-p> で行き来する
-- 旧 lua/config/fzf_path_grep.lua の snacks.nvim 移植版
--
-- 2 つの条件を保持したまま、どちらを編集するかを切り替える:
--   ファイルモード: 本文条件にヒットするファイル (rg -l) を、パス条件であいまい検索する
--   grep モード   : パス条件に合うファイル (ファイルモードで絞り込まれた候補) の中を live grep する
local M = {}

local MAX_PATHS_CHARS = vim.fn.has("win32") == 1 and 6000 or 100000

local function make_title(st, mode)
  if mode == "files" then
    return st.grep_query ~= "" and ("Files [grep: %s]"):format(st.grep_query) or "Files"
  end
  local note = ""
  if st.path_query ~= "" then
    note = st.paths and (" [path: %s (%d files)]"):format(st.path_query, #st.paths)
        or (" [path: %s (多すぎるため絞り込みなし)]"):format(st.path_query)
  end
  return "Grep" .. note
end

-- 直後に値を取る rg のオプション ("-g *.lua" の "*.lua" を単独の glob と区別するため)
local RG_VALUE_FLAGS = {}
for _, flag in ipairs({
  "-g", "--glob", "--iglob", "-t", "--type", "-T", "--type-not", "-d", "--max-depth",
  "-m", "--max-count", "-E", "--encoding", "-j", "--threads", "--max-filesize",
}) do
  RG_VALUE_FLAGS[flag] = true
end

-- "pattern -- *.lua !test/* -t lua" を pattern と rg の引数に分割
-- "-" で始まらない語は glob とみなし、それ以外は rg のオプションとしてそのまま渡す
local function split_query(query)
  if not query:find("%s%-%-%s") then
    return query, {}
  end
  local pattern, tokens = Snacks.picker.util.parse(query)
  local args, is_value = {}, false
  for _, token in ipairs(tokens) do
    if is_value or token:sub(1, 1) == "-" then
      table.insert(args, token)
    elseif token ~= "" then
      table.insert(args, "--iglob=" .. token)
    end
    is_value = not is_value and RG_VALUE_FLAGS[token] == true
  end
  return pattern, args
end

-- grep の finder。snacks は " -- " の後ろを rg の引数としてしか扱わないので、glob を引数に直して渡す
function M.grep_finder(opts, ctx)
  local pattern, args = split_query(ctx.filter.search)
  if #args > 0 then
    ctx = ctx:clone(opts)
    ctx.filter = ctx.filter:clone()
    ctx.filter.search = pattern .. " -- " .. table.concat(args, " ")
  end
  return require("snacks.picker.source.grep").grep(opts, ctx)
end

-- ファイルモードを開く
function M.files(opts, st)
  st = st or { path_query = "", grep_query = "" }
  opts = opts or {}
  local cwd = opts.cwd or vim.fn.getcwd()
  local title = make_title(st, "files")

  if st.grep_query == "" then
    Snacks.picker.files(vim.tbl_deep_extend("force", opts, {
      cwd = cwd,
      pattern = st.path_query,
      title = title,
      path_grep = st,
    }))
    return
  end

  local pattern, extra_args = split_query(st.grep_query)
  local args = { "--files-with-matches", "--color=never", "--smart-case" }
  vim.list_extend(args, extra_args)
  table.insert(args, "-e")
  table.insert(args, pattern)

  Snacks.picker.pick(vim.tbl_deep_extend("force", opts, {
    source = "files",
    cwd = cwd,
    pattern = st.path_query,
    title = title,
    path_grep = st,
    finder = "proc",
    cmd = "rg",
    args = args,
    transform = function(item)
      item.file = item.text
      item.cwd = cwd
      return item
    end,
  }))
end

-- grep モードを開く
function M.live_grep(opts, st)
  st = st or { path_query = "", grep_query = "" }
  opts = opts or {}
  local cwd = opts.cwd or vim.fn.getcwd()

  local grep_opts = vim.tbl_deep_extend("force", opts, {
    cwd = cwd,
    search = st.grep_query,
    title = make_title(st, "grep"),
    path_grep = st,
  })
  if st.paths then
    if #st.paths == 0 then
      vim.notify("該当ファイルが 0 件のため全体を検索します", vim.log.levels.INFO)
    else
      grep_opts.dirs = st.paths
    end
  end
  Snacks.picker.grep(grep_opts)
end

-- ファイルモード → grep モード
function M.files_to_grep(picker)
  local st = vim.deepcopy(picker.opts.path_grep or { grep_query = "" })
  local cwd = picker:cwd()
  -- 入力欄にディレクトリ部分を含む picker (パス挿入) もあるため、実際に照合している検索語を使う
  st.path_query = picker.matcher.pattern
  st.paths = nil

  if st.path_query ~= "" then
    local items = picker:items()
    local paths, chars = {}, 0
    for _, item in ipairs(items) do
      local file = item.file
      if file and file ~= "" then
        local full = vim.fs.is_absolute and vim.fs.is_absolute(file) and file
            or (file:match("^/") or file:match("^%a:[/\\]")) and file
            or vim.fs.joinpath(cwd, file)
        table.insert(paths, full)
        chars = chars + #full + 3
        if chars > MAX_PATHS_CHARS then
          paths = nil
          break
        end
      end
    end
    st.paths = paths
  end

  picker:close()
  vim.schedule(function()
    M.live_grep({ cwd = cwd }, st)
  end)
end

-- grep モード → ファイルモード
function M.grep_to_files(picker)
  local st = vim.deepcopy(picker.opts.path_grep or { path_query = "" })
  local cwd = picker:cwd()
  st.grep_query = picker.input:get() or ""
  st.paths = nil

  picker:close()
  vim.schedule(function()
    M.files({ cwd = cwd }, st)
  end)
end

return M

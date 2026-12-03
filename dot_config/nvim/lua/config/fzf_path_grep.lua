-- fzf-lua: ファイル検索 (パス条件) と live grep (本文条件) を <C-p> で行き来する
--
-- 2 つの条件を保持したまま、どちらを編集するかを切り替える:
--   ファイルモード: 本文条件にヒットするファイル (rg -l) を、パス条件であいまい検索する
--   grep モード   : パス条件に合うファイル (ファイルモードで絞り込まれた候補) の中を live grep する
-- 条件はピッカーの opts.path_grep に入れて受け渡す。

local M = {}

-- rg に渡すファイル一覧の文字数の上限。超えたらパス絞り込みをあきらめて全体を grep する
-- (Windows はコマンドライン長の制限が厳しい)
local MAX_PATHS_CHARS = vim.fn.has("win32") == 1 and 6000 or 100000

local function title(st, mode)
  if mode == "files" then
    return st.grep_query ~= "" and (" Files [grep: %s] "):format(st.grep_query) or " Files "
  end
  local note = ""
  if st.path_query ~= "" then
    note = st.paths and (" [path: %s (%d files)] "):format(st.path_query, #st.paths)
        or (" [path: %s (多すぎるため絞り込みなし)] "):format(st.path_query)
  end
  return " Grep" .. note .. " "
end

-- "pattern -- glob1 glob2" を pattern と glob の配列に分ける (fzf-lua の rg_glob と同じ書式)
local function split_glob(query)
  local pattern, globs = query:match("^(.-)%s%-%-%s(.*)$")
  if not pattern then return query, {} end
  return pattern, vim.split(vim.trim(globs), "%s+", { trimempty = true })
end

-- 本文条件にヒットするファイルを列挙するコマンド
local function files_with_matches_cmd(grep_query)
  local shellescape = require("fzf-lua.libuv").shellescape
  local pattern, globs = split_glob(grep_query)
  if pattern == "" then return nil end
  local args = { "rg", "--files-with-matches", "--color=never", "--smart-case" }
  for _, g in ipairs(globs) do
    table.insert(args, "--iglob=" .. shellescape(g))
  end
  table.insert(args, "-e")
  table.insert(args, shellescape(pattern))
  return table.concat(args, " ")
end

function M.files(opts, st)
  st = st or { path_query = "", grep_query = "" }
  opts = vim.tbl_deep_extend("force", opts or {}, {
    query = st.path_query,
    cmd = files_with_matches_cmd(st.grep_query),
    path_grep = st,
    winopts = { title = title(st, "files") },
  })
  require("fzf-lua").files(opts)
end

function M.live_grep(opts, st)
  st = st or { path_query = "", grep_query = "" }
  opts = vim.tbl_deep_extend("force", opts or {}, {
    search = st.grep_query,
    no_esc = true, -- 入力した正規表現をそのまま使う
    path_grep = st,
    winopts = { title = title(st, "grep") },
  })
  opts.search_paths = st.paths
  if st.paths and #st.paths == 0 then
    -- 該当ファイル 0 件: rg の "No files were searched" 警告を一覧に出さない
    opts.rg_opts = require("fzf-lua.config").globals.grep.rg_opts .. " --no-messages"
  end
  require("fzf-lua").live_grep(opts)
end

-- ファイルモード → grep モード (select-all+accept で、絞り込まれた候補が全部 selected に入る)
function M.files_to_grep(selected, opts)
  local path = require("fzf-lua.path")
  local st = vim.deepcopy(opts.path_grep or { grep_query = "" })
  st.path_query = opts.last_query or ""
  st.paths = nil
  if st.path_query ~= "" then
    local paths, chars = {}, 0
    for _, item in ipairs(selected) do
      local entry = path.entry_to_file(item, opts)
      if entry and entry.path and entry.path ~= "<none>" then
        table.insert(paths, entry.path)
        chars = chars + #entry.path + 3
        if chars > MAX_PATHS_CHARS then
          paths = nil
          break
        end
      end
    end
    st.paths = paths
  end
  M.live_grep({ cwd = opts.cwd }, st)
end

-- grep モード → ファイルモード
function M.grep_to_files(_, opts)
  local st = vim.deepcopy(opts.path_grep or { path_query = "" })
  st.grep_query = opts.last_query or ""
  st.paths = nil
  M.files({ cwd = opts.cwd }, st)
end

-- fzf-lua の setup に渡す actions
M.files_action = { fn = M.files_to_grep, prefix = "select-all", desc = "grep-in-matches" }
M.grep_action = { fn = M.grep_to_files, desc = "files-of-matches" }

return M

-- chezmoi の [diff] command から `nvim -l chezmoi-diff.lua <destination> <target>` で呼ばれる。
-- 人が端末で実行したときは `nvim -d` を開き、AI エージェントや端末のない環境 (パイプ・CI など) では
-- 入力待ちで止まらないように unified diff を標準出力へ書く。
local uv = vim.uv or vim.loop
local old, new = arg[1], arg[2]

-- エージェントは擬似端末上でコマンドを実行することもあるため、端末の有無だけでなく環境変数も見る
local agent_vars = { "AI_AGENT", "CLAUDECODE", "ANTIGRAVITY_AGENT", "ANTIGRAVITY_CONVERSATION_ID" }

local function interactive()
  for _, name in ipairs(agent_vars) do
    if (os.getenv(name) or "") ~= "" then
      return false
    end
  end
  return uv.guess_handle(0) == "tty" and uv.guess_handle(1) == "tty"
end

if interactive() then
  local code
  local handle, err = uv.spawn(vim.v.progpath, { args = { "-d", old, new }, stdio = { 0, 1, 2 } }, function(c)
    code = c
  end)
  if not handle then
    io.stderr:write("chezmoi-diff: " .. tostring(err) .. "\n")
    os.exit(1)
  end
  while code == nil do
    uv.run("once")
  end
  handle:close()
  os.exit(code)
end

-- 存在しないファイルは空として扱う (新規作成・削除の差分)
local function read(path)
  local stat = uv.fs_stat(path)
  if not stat then
    return "", "/dev/null"
  end
  if stat.type == "directory" then
    return "", path .. " (directory)"
  end
  local file, err = io.open(path, "rb")
  if not file then
    io.stderr:write("chezmoi-diff: " .. tostring(err) .. "\n")
    os.exit(1)
  end
  local text = file:read("*a")
  file:close()
  return text, path
end

local old_text, old_name = read(old)
local new_text, new_name = read(new)
io.stdout:write("--- ", old_name, "\n+++ ", new_name, "\n")
if old_text:find("\0", 1, true) or new_text:find("\0", 1, true) then
  io.stdout:write(old_text == new_text and "" or "Binary files differ\n")
else
  local diff = (vim.text and vim.text.diff) or vim.diff
  io.stdout:write(diff(old_text, new_text, { ctxlen = 3 }))
end
io.stdout:flush()

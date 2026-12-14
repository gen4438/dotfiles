-- バッファ上の数式を Neovim 内の Lua で計算する (メモ兼計算機ユーティリティ)
--
-- 外部プロセスを起動しないため、Windows を含む全環境で即座に動作する。
-- 対応機能:
--   - 四則演算・累乗・剰余・16進リテラル (0x...)・桁区切り (1,200 / 1_000)
--   - 数学関数 (sqrt, sin, log, round, sum, avg 等) とビット演算 (band, bor 等)
--   - Markdown の箇条書き・ラベル ("交通費: ...")・末尾コメント ("# ...", "// ...") を保持
--   - 変数定義 ("price = 1200") と直前結果 ("ans") の引き継ぎ (同じ段落内を先読み)
--   - 選択範囲 / 段落の縦合計・平均 (M.sum)
local M = {}

local CALC_ENV = {
  abs = math.abs,
  acos = math.acos,
  asin = math.asin,
  atan = math.atan,
  atan2 = math.atan2,
  avg = function(...)
    local n = select("#", ...)
    if n == 0 then
      error("avg() には 1 つ以上の引数が必要です", 0)
    end
    local s = 0
    for i = 1, n do
      s = s + select(i, ...)
    end
    return s / n
  end,
  ceil = math.ceil,
  cos = math.cos,
  cosh = math.cosh,
  deg = math.deg,
  e = math.exp(1),
  exp = math.exp,
  floor = math.floor,
  fmod = math.fmod,
  ln = math.log,
  log = math.log,
  log10 = math.log10,
  max = math.max,
  min = math.min,
  pi = math.pi,
  pow = math.pow,
  rad = math.rad,
  round = function(x)
    return x >= 0 and math.floor(x + 0.5) or math.ceil(x - 0.5)
  end,
  sin = math.sin,
  sinh = math.sinh,
  sqrt = math.sqrt,
  sum = function(...)
    local s = 0
    for i = 1, select("#", ...) do
      s = s + select(i, ...)
    end
    return s
  end,
  tan = math.tan,
  tanh = math.tanh,
}

local ok_bit, bit = pcall(require, "bit")
if ok_bit then
  for _, name in ipairs({ "arshift", "band", "bnot", "bor", "bxor", "lshift", "rshift" }) do
    CALC_ENV[name] = bit[name]
  end
end

local LUA_KEYWORDS = {
  ["and"] = true, ["break"] = true, ["do"] = true, ["else"] = true, ["elseif"] = true,
  ["end"] = true, ["false"] = true, ["for"] = true, ["function"] = true, ["goto"] = true,
  ["if"] = true, ["in"] = true, ["local"] = true, ["nil"] = true, ["not"] = true,
  ["or"] = true, ["repeat"] = true, ["return"] = true, ["then"] = true, ["true"] = true,
  ["until"] = true, ["while"] = true,
}

--- 53bit 未満の整数を大文字16進文字列に変換する (Windows の "%X" 32bit 上限を回避)
---@param n number
---@return string
local function to_hex(n)
  local sign = n < 0 and "-" or ""
  n = math.abs(n)
  if n == 0 then
    return "0"
  end
  local digits = {}
  while n > 0 do
    local r = n % 16
    digits[#digits + 1] = ("0123456789ABCDEF"):sub(r + 1, r + 1)
    n = math.floor(n / 16)
  end
  return sign .. table.concat(digits):reverse()
end

--- 数値を表示用文字列にフォーマットする
---@param val number
---@param obase? 10|16
---@return string? result
---@return string? err
local function format_number(val, obase)
  if val ~= val or math.abs(val) == math.huge then
    return nil, "計算結果が無効です (NaN / Inf)"
  end
  if obase == 16 then
    if val ~= math.floor(val) then
      return nil, "16進出力は整数のみ対応しています"
    end
    if math.abs(val) >= 2 ^ 53 then
      return nil, "値が大きすぎます (2^53 未満に対応)"
    end
    return to_hex(val)
  end
  if val == math.floor(val) and math.abs(val) < 2 ^ 53 then
    return ("%.0f"):format(val == 0 and 0 or val) -- -0 を防ぐ
  end
  return ("%.14g"):format(val)
end

--- 桁区切りのカンマ (1,200,000) とアンダースコア (1_000_000 / 0xFF_00) を除去する
---@param expr string
---@return string
local function strip_separators(expr)
  expr = expr:gsub("%f[%w_]0[xX][%x_]+", function(tok)
    return tok:gsub("_", "")
  end)
  expr = expr:gsub("%f[%w_]%d[%d_%.]*", function(tok)
    return tok:gsub("_", "")
  end)
  local prev
  repeat
    prev = expr
    expr = expr:gsub("(%d),(%d%d%d)(%f[^%d])", "%1%2")
  until expr == prev
  return expr
end

--- 16進とみなせる整数トークンに 0x を付ける (FF+10 -> 0xFF+0x10)。関数名 (後ろが "(") は除外
local function prefix_hex(expr)
  local out = {}
  local i = 1
  while i <= #expr do
    local s, e = expr:find("[%w_]+", i)
    if not s then
      out[#out + 1] = expr:sub(i)
      break
    end
    out[#out + 1] = expr:sub(i, s - 1)
    local token = expr:sub(s, e)
    local is_call = expr:match("^%s*%(", e + 1) ~= nil
    local digits = token:gsub("^0[xX]", "")
    if not is_call and digits:match("^%x+$") then
      out[#out + 1] = "0x" .. digits
    else
      out[#out + 1] = token
    end
    i = e + 1
  end
  return table.concat(out)
end

--- 数式の文字列を評価して (数値, エラー) を返す
---@param expr string
---@param ibase? 10|16
---@param env? table
---@return number? val
---@return string? err
local function eval_number(expr, ibase, env)
  expr = strip_separators(expr)
  if ibase == 16 then
    expr = prefix_hex(expr)
  end
  -- 関数定義や文字列連結による意図しない評価を禁止
  if expr:find("%f[%a_]function%f[^%a_]") or expr:find("..", 1, true) then
    return nil, "使用できない構文が含まれています"
  end

  local fn, load_err = load("return (" .. expr .. ")", "calc", "t", env or CALC_ENV)
  if not fn then
    return nil, (load_err or "構文エラー"):gsub('^%[string "calc"%]:%d+:%s*', "")
  end

  local ok, val = pcall(fn)
  if not ok then
    return nil, tostring(val):gsub('^%[string "calc"%]:%d+:%s*', "")
  end
  if type(val) ~= "number" then
    return nil, "計算結果が数値ではありません"
  end
  if val ~= val or math.abs(val) == math.huge then
    return nil, "計算結果が無効です (NaN / Inf)"
  end
  return val
end

--- 数式の文字列を計算する
---@param expr string
---@param ibase? 10|16 数値の基数
---@param obase? 10|16 出力の基数
---@param env? table 変数環境
---@return string? result
---@return string? err
---@return number? num_val
function M.calc(expr, ibase, obase, env)
  local val, err = eval_number(expr, ibase, env)
  if not val then
    return nil, err
  end
  local formatted, fmt_err = format_number(val, obase)
  if not formatted then
    return nil, fmt_err
  end
  return formatted, nil, val
end

--- 行テキストを prefix (インデント/箇条書き/ラベル), body (式本体), suffix (末尾コメント/空白) に分ける
---@param text string
---@return string prefix
---@return string body
---@return string suffix
local function split_line_parts(text)
  -- 行全体がコメントまたは Markdown 見出しならスキップ
  if text:match("^%s*#") or text:match("^%s*//") then
    return text, "", ""
  end

  -- 末尾コメント (" # ..." / " // ...") を退避
  local c_hash = text:find("%s+#")
  local c_slash = text:find("%s+//")
  local comment_pos = c_hash and c_slash and math.min(c_hash, c_slash) or c_hash or c_slash
  local head, suffix
  if comment_pos then
    head = text:sub(1, comment_pos - 1)
    suffix = text:sub(comment_pos)
  else
    local ws = text:match("(%s*)$")
    head = text:sub(1, #text - #ws)
    suffix = ws
  end

  -- 先頭からインデント / 引用 / Markdown リスト記号 / チェックボックスを剥がす
  local prefix, rest = head:match("^(%s*)(.*)$")
  local quote = rest:match("^(>%s*)")
  if quote then
    prefix, rest = prefix .. quote, rest:sub(#quote + 1)
  end
  local bullet = rest:match("^([-*+]%s+)") or rest:match("^(%d+[.)]%s+)")
  if bullet then
    prefix, rest = prefix .. bullet, rest:sub(#bullet + 1)
  end
  local checkbox = rest:match("^(%[[ xX]%]%s+)")
  if checkbox then
    prefix, rest = prefix .. checkbox, rest:sub(#checkbox + 1)
  end

  -- 先頭のラベル ("交通費: " / "ランチ：") を剥がす ("=" より前にある最初のコロン)
  local colon_end
  local c1 = rest:find(":", 1, true)
  local c2_s, c2_e = rest:find("：", 1, true)
  if c1 and (not c2_s or c1 < c2_s) then
    colon_end = c1
  elseif c2_e then
    colon_end = c2_e
  end
  if colon_end and not rest:sub(1, colon_end - 1):find("=", 1, true) then
    local ws = rest:match("^%s*", colon_end + 1)
    prefix = prefix .. rest:sub(1, colon_end + #ws)
    rest = rest:sub(colon_end + #ws + 1)
  end

  return prefix, vim.trim(rest), suffix
end

--- "式 = 結果" を式と区切りに分ける。結果がまだなければ区切りは " = "
---@return string expr
---@return string separator
local function split_result(body)
  local expr, separator, result = body:match("^(.-)(%s*=%s*)([^=]*)$")
  if not expr then
    return body, " = "
  end
  return expr, result == "" and " = " or separator
end

--- 行本体を評価し、置換後テキストと変数の更新を行う
---@param body string
---@param ibase 10|16
---@param obase 10|16
---@param keep_expr boolean
---@param env table
---@return string? replaced
---@return string? err
local function eval_body(body, ibase, obase, keep_expr, env)
  -- 変数代入形式: "var = rhs" (例: "price = 1200", "subtotal = price * count = 6000")
  local var_name, assign_sep, rhs = body:match("^([%a_][%w_]*)(%s*=%s*)(.+)$")
  if var_name and not LUA_KEYWORDS[var_name] and rhs:sub(1, 1) ~= "=" then
    local expr, res_sep = rhs, " = "
    local has_prev_result = rhs:find("=", 1, true) ~= nil
    if keep_expr and has_prev_result then
      expr, res_sep = split_result(rhs)
    end
    local result, err, num_val = M.calc(expr, ibase, obase, env)
    if not result then
      return nil, err
    end
    env[var_name] = num_val
    env.ans = num_val
    -- "price = 1200" や "price = 1,200" のように右辺が結果そのものなら表記を変えない
    if not keep_expr then
      return var_name .. assign_sep .. result
    end
    if not has_prev_result and strip_separators(expr) == result then
      return body
    end
    return var_name .. assign_sep .. expr .. res_sep .. result
  end

  local expr, separator = body, ""
  if keep_expr then
    expr, separator = split_result(body)
  end
  local result, err, num_val = M.calc(expr, ibase, obase, env)
  if not result then
    return nil, err
  end
  env.ans = num_val
  return keep_expr and (expr .. separator .. result) or result
end

--- 指定行が含まれる段落の先頭行 (0-indexed) を返す (空行・Markdown 見出しで区切る)
---@param row number 0-indexed
---@return number
local function paragraph_start(row)
  local start = row
  while start > 0 do
    local prev = vim.api.nvim_buf_get_lines(0, start - 1, start, false)[1]
    if prev:match("^%s*$") or prev:match("^%s*#+%s") then
      break
    end
    start = start - 1
  end
  return start
end

--- 同じ段落の先行行から変数と ans を環境へ読み込む (計算できない行は無視)
---@param start_row number 0-indexed
---@param ibase 10|16
---@param obase 10|16
---@return table env
local function create_env(start_row, ibase, obase)
  local env = setmetatable({}, { __index = CALC_ENV })
  local para_top = paragraph_start(start_row)
  if para_top < start_row then
    local lines = vim.api.nvim_buf_get_lines(0, para_top, start_row, false)
    for _, line in ipairs(lines) do
      local _, body = split_line_parts(line)
      if body ~= "" then
        eval_body(body, ibase, obase, true, env)
      end
    end
  end
  return env
end

--- 計算対象の範囲を { 行, 開始列, 終了列 } (0-indexed, 終了列は含まない) で返す
local function target_ranges()
  local mode = vim.fn.mode()
  if not mode:match("^[vV\22]") then
    local row = vim.api.nvim_win_get_cursor(0)[1] - 1
    return { { row, 0, #vim.api.nvim_get_current_line() } }
  end
  local ranges = {}
  local region = vim.fn.getregionpos(vim.fn.getpos("v"), vim.fn.getpos("."), { type = mode })
  for _, p in ipairs(region) do
    local row, first, last = p[1][2] - 1, p[1][3], p[2][3]
    -- 矩形選択に届かない短い行は列が 0 になる
    if first > 0 then
      local line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]
      ranges[#ranges + 1] = { row, first - 1, math.min(last, #line) }
    end
  end
  return ranges
end

--- 現在行、または選択範囲の各行を計算する
---@param ibase 10|16
---@param obase 10|16
---@param keep_expr? boolean 行単位 (ノーマル / V) では式を残して "式 = 結果" にし、
---  すでに結果があれば更新する。v / 矩形は行の一部なので常に結果へ置き換える
function M.run(ibase, obase, keep_expr)
  local mode = vim.fn.mode()
  local is_linewise = mode ~= "v" and mode ~= "\22"
  keep_expr = keep_expr and is_linewise

  local ranges = target_ranges()
  if #ranges == 0 then
    return
  end
  local env = create_env(ranges[1][1], ibase, obase)
  local edits = {}

  for _, range in ipairs(ranges) do
    local row, first, last = unpack(range)
    local text = vim.api.nvim_buf_get_text(0, row, first, row, last, {})[1]
    if is_linewise then
      local prefix, body, suffix = split_line_parts(text)
      if body ~= "" then
        local replaced, err = eval_body(body, ibase, obase, keep_expr, env)
        if not replaced then
          vim.notify(("計算エラー (%d 行目): %s"):format(row + 1, err), vim.log.levels.ERROR)
          return
        end
        edits[#edits + 1] = { row, first, last, prefix .. replaced .. suffix }
      end
    else
      local indent, body = text:match("^(%s*)(.-)%s*$")
      if body ~= "" then
        local result, err, num_val = M.calc(body, ibase, obase, env)
        if not result then
          vim.notify(("計算エラー (%d 行目): %s"):format(row + 1, err), vim.log.levels.ERROR)
          return
        end
        env.ans = num_val
        first = first + #indent
        edits[#edits + 1] = { row, first, first + #body, result }
      end
    end
  end

  for _, edit in ipairs(edits) do
    vim.api.nvim_buf_set_text(0, edit[1], edit[2], edit[1], edit[3], { edit[4] })
  end
  if mode:match("^[vV\22]") then
    vim.cmd.normal({ "\27", bang = true }) -- <Esc>
  end
end

--- テキストから集計用の数値を 1 つ取り出す ("=" があれば右辺優先、なければ末尾の数値)
---@param text string
---@param is_linewise boolean
---@return number?
local function extract_number(text, is_linewise)
  local target = text
  if is_linewise then
    local _, body = split_line_parts(text)
    target = body
  else
    target = vim.trim(text)
  end
  if target == "" then
    return nil
  end
  local rhs = target:match("=([^=]*)$")
  if rhs then
    target = vim.trim(rhs)
  end
  target = strip_separators(target)

  local last_num
  for sign, hex in target:gmatch("(%-?)(0[xX]%x+)") do
    local n = tonumber(hex)
    if n then
      last_num = sign == "-" and -n or n
    end
  end
  if last_num then
    return last_num
  end
  for token in target:gmatch("%-?%d+%.?%d*") do
    local n = tonumber(token)
    if n then
      last_num = n
    end
  end
  return last_num
end

--- 選択範囲 (またはノーマルモードでは現在の段落) の数値を集計して通知・ヤンクする
function M.sum()
  local mode = vim.fn.mode()
  local is_linewise = mode ~= "v" and mode ~= "\22"
  local texts = {}

  if mode:match("^[vV\22]") then
    for _, range in ipairs(target_ranges()) do
      local row, first, last = unpack(range)
      texts[#texts + 1] = vim.api.nvim_buf_get_text(0, row, first, row, last, {})[1]
    end
  else
    local row = vim.api.nvim_win_get_cursor(0)[1] - 1
    local top = paragraph_start(row)
    local total_lines = vim.api.nvim_buf_line_count(0)
    local bottom = row
    while bottom + 1 < total_lines do
      local next_line = vim.api.nvim_buf_get_lines(0, bottom + 1, bottom + 2, false)[1]
      if next_line:match("^%s*$") or next_line:match("^%s*#+%s") then
        break
      end
      bottom = bottom + 1
    end
    texts = vim.api.nvim_buf_get_lines(0, top, bottom + 1, false)
  end

  local total, count = 0, 0
  for _, text in ipairs(texts) do
    local n = extract_number(text, is_linewise)
    if n then
      total = total + n
      count = count + 1
    end
  end

  if mode:match("^[vV\22]") then
    vim.cmd.normal({ "\27", bang = true }) -- <Esc>
  end
  if count == 0 then
    vim.notify("合計できる数値が見つかりません", vim.log.levels.WARN)
    return
  end

  local total_str = format_number(total, 10) or tostring(total)
  local avg_str = format_number(total / count, 10) or tostring(total / count)
  vim.fn.setreg("+", total_str)
  vim.fn.setreg('"', total_str)
  vim.notify(("合計: %s (%d件, 平均: %s) [ヤンク済み]"):format(total_str, count, avg_str), vim.log.levels.INFO)
end

return M

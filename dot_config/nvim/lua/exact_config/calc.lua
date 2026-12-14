-- バッファ上の数式を Neovim 内の Lua で計算する
--
-- 外部プロセスを起動しないため、Windows を含む全環境で即座に動作する。
-- 通常の四則演算・累乗・剰余・16進リテラル (0x...)・math 関数 (sqrt, sin, log 等) に対応。
-- 計算できない行があれば、バッファを変更せずに通知する。
local M = {}

local CALC_ENV = {
  abs = math.abs,
  acos = math.acos,
  asin = math.asin,
  atan = math.atan,
  atan2 = math.atan2,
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
  tan = math.tan,
  tanh = math.tanh,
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

--- 16進とみなせる整数トークンに 0x を付ける (FF+10 -> 0xFF+0x10)
local function prefix_hex(expr)
  return (expr:gsub("[%w_]+", function(token)
    local digits = token:gsub("^0[xX]", "")
    if digits:match("^%x+$") then
      return "0x" .. digits
    end
  end))
end

--- 数式の文字列を計算する
---@param expr string
---@param ibase? 10|16 数値の基数
---@param obase? 10|16 出力の基数
---@return string? result
---@return string? err
function M.calc(expr, ibase, obase)
  if ibase == 16 then
    expr = prefix_hex(expr)
  end
  -- 関数定義や文字列連結による意図しない評価を禁止
  if expr:find("%f[%a_]function%f[^%a_]") or expr:find("..", 1, true) then
    return nil, "使用できない構文が含まれています"
  end

  local fn, load_err = load("return (" .. expr .. ")", "calc", "t", CALC_ENV)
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

--- 現在行、または選択範囲の各行を計算する
---@param ibase 10|16
---@param obase 10|16
---@param keep_expr? boolean 行単位 (ノーマル / V) では式を残して "式 = 結果" にし、
---  すでに結果があれば更新する。v / 矩形は行の一部なので常に結果へ置き換える
function M.run(ibase, obase, keep_expr)
  local mode = vim.fn.mode()
  keep_expr = keep_expr and mode ~= "v" and mode ~= "\22"
  local edits = {}
  for _, range in ipairs(target_ranges()) do
    local row, first, last = unpack(range)
    local text = vim.api.nvim_buf_get_text(0, row, first, row, last, {})[1]
    -- 前後の空白 (インデントなど) は残す。空行は飛ばす
    local indent, body = text:match("^(%s*)(.-)%s*$")
    if body ~= "" then
      local expr, separator = body, ""
      if keep_expr then
        expr, separator = split_result(body)
      end
      local result, err = M.calc(expr, ibase, obase)
      if not result then
        vim.notify(("計算エラー (%d 行目): %s"):format(row + 1, err), vim.log.levels.ERROR)
        return
      end
      first = first + #indent
      edits[#edits + 1] = { row, first, first + #body, keep_expr and expr .. separator .. result or result }
    end
  end
  for _, edit in ipairs(edits) do
    vim.api.nvim_buf_set_text(0, edit[1], edit[2], edit[1], edit[3], { edit[4] })
  end
  if vim.fn.mode():match("^[vV\22]") then
    vim.cmd.normal({ "\27", bang = true }) -- <Esc>
  end
end

return M

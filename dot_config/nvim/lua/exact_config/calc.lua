-- バッファ上の数式を fend (https://github.com/printfn/fend) で計算する
--
-- fend は .chezmoiexternal.toml.tmpl で ~/.local/bin に入る。
-- シェルを通さず直接起動するので、Windows でも 'shell' の設定に左右されない。
-- 計算できない行があれば、バッファを変更せずに通知する。
local M = {}

---@return string? path
local function fend_path()
  if vim.fn.executable("fend") == 1 then
    return "fend"
  end
  -- GUI から起動した場合など、PATH に ~/.local/bin がないとき
  local path = vim.fs.joinpath(vim.uv.os_homedir(), ".local", "bin", "fend")
  if vim.fn.has("win32") == 1 then
    path = path .. ".exe"
  end
  return vim.fn.executable(path) == 1 and path or nil
end

---@param expr string
---@return string? result
---@return string? err
local function run(expr)
  local fend = fend_path()
  if not fend then
    return nil, "fend が見つかりません (chezmoi apply でインストールされます)"
  end
  -- "--" がないと、式と同名のファイルがあるときにその中身が評価される
  local ok, res = pcall(function()
    return vim.system({ fend, "--", expr }, { text = true }):wait(5000)
  end)
  if not ok then
    return nil, tostring(res)
  elseif res.code == 124 then
    return nil, "計算が時間内に終わりませんでした"
  end
  local out = vim.trim(res.stdout or "")
  if res.code ~= 0 or out == "" or out:find("\n") then
    local err = vim.trim(res.stderr or ""):gsub("^Error: ", "")
    return nil, err ~= "" and err or "計算結果を得られません"
  end
  return out
end

--- 16進とみなせる数値に 0x を付ける (FF+10 -> 0xFF+0x10)
local function prefix_hex(expr)
  return (expr:gsub("[%w_.]+", function(token)
    local digits = token:gsub("^0[xX]", "")
    if digits:match("^%x+%.?%x*$") then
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
  if obase == 16 then
    expr = expr .. " to base 16"
  elseif ibase == 16 then
    expr = expr .. " to decimal"
  end

  local out, err = run(expr)
  if not out then
    return nil, err
  end
  local result, approx = out:gsub("^approx%. ", "")
  -- 近似値は小数 10 桁で丸められ、小さい値が 0 になる。有効 15 桁のほうが
  -- 精度が高くなる (整数部が短い) ときだけ計算し直す
  local int = result:match("^%-?(%x+)%.?%x*$")
  if approx > 0 and int and #int < 5 then
    local precise = run(expr .. " to 15 sf")
    result = precise and precise:gsub("^approx%. ", "") or result
  end
  if obase == 16 then
    result = result:gsub("^(%-?)0x", "%1"):upper()
  end
  return result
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

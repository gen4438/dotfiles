-- vim-slime 共通設定 (Linux / Windows 両対応)
-- exact_plugins/vim-slime.lua と _windows/exact_plugins/vim-slime.lua から呼び出す
local M = {}

local ESC = "\27"
local CTRL_C = "\3"
local CTRL_U = "\21" -- 行をクリア (bash/zsh/ipython 等)
local VISUAL_BLOCK = "\22" -- <C-v>

local IPYTHON_START_CMD = 'ipython --ext=autoreload -i -c "%autoreload 2"'

--------------------------------------------------------------------------------
-- Windows psmux 対応 (slime#common#system の上書き + 隣接ペイン解決)
--------------------------------------------------------------------------------

local function setup_psmux_override(pwsh)
  local tmpdir = vim.fn.tempname()
  vim.fn.mkdir(tmpdir .. "/autoload/slime", "p")
  local override_path = tmpdir .. "/autoload/slime/common.vim"
  local f = io.open(override_path, "w")
  if not f then
    vim.notify("vim-slime: psmux オーバーライドファイルを作成できません: " .. override_path, vim.log.levels.ERROR)
    return
  end

  vim.g.slime_psmux_pwsh = pwsh
  f:write([[
let s:psmux_pending_text = ""

function! slime#common#system(cmd_template, args, ...) abort
  let cmd = call('printf', [a:cmd_template] + copy(a:args))

  if get(g:, 'slime_debug', 0)
    echom "slime system (psmux): " . cmd
  endif

  " load-buffer: テキストを保持するだけ (後続の paste-buffer で送信)
  if cmd =~# 'load-buffer'
    let s:psmux_pending_text = a:0 > 0 ? a:1 : ""
    return ""
  endif

  " paste-buffer → send-keys -l に置き換え
  " (pending が空でも psmux の paste-buffer は動作しないため必ず傍受する)
  if cmd =~# 'paste-buffer'
    let base_cmd = matchstr(cmd, '^tmux\s\+\S\+\s\+\S\+')
    let target = matchstr(cmd, '-t\s\+\zs\S\+')
    let text = s:psmux_pending_text
    let s:psmux_pending_text = ""

    if base_cmd ==# "" || target ==# ""
      echohl WarningMsg
      echom "slime (psmux): paste-buffer コマンドを解析できません: " . cmd
      echohl None
      return ""
    endif

    let has_newline = (text =~# '\(\r\n\|\r\|\n\)$')
    let text = substitute(text, '\(\r\n\|\r\|\n\)$', '', '')

    let result = ""
    if text !=# ""
      let tmpfile = tempname()
      call writefile(split(text, "\n", 1), tmpfile, 'b')
      let send_cmd = base_cmd . ' send-keys -l -t ' . target
            \ . ' ([System.IO.File]::ReadAllText("' . tmpfile . '"))'

      if get(g:, 'slime_debug', 0)
        echom "slime system (psmux send-keys): " . send_cmd
      endif

      let result = system([g:slime_psmux_pwsh, "-NoProfile", "-Command", send_cmd])
      call delete(tmpfile)
      if v:shell_error != 0
        echohl WarningMsg
        echom "slime (psmux): send-keys が失敗しました: " . result
        echohl None
      endif
    endif

    if has_newline
      call system([g:slime_psmux_pwsh, "-NoProfile", "-Command",
            \ base_cmd . ' send-keys -t ' . target . ' Enter'])
    endif

    return result
  endif

  " その他のコマンド (send-keys cancel, send-keys Enter 等)
  return system([g:slime_psmux_pwsh, "-NoProfile", "-Command", cmd])
endfunction
]])
  f:close()
  -- 先にオリジナルを読み込んでおくことで、以降の autoload が上書きし直すのを防ぐ
  vim.cmd("runtime autoload/slime/common.vim")
  vim.cmd("source " .. vim.fn.fnameescape(override_path))
end

-- $TMUX_PANE から同ウィンドウ内の +offset 番目のペインIDを取得する (psmux 向け)
local function get_psmux_next_pane(pwsh, offset)
  offset = offset or 1
  local fallback = ":.+" .. offset
  local my_pane = vim.env.TMUX_PANE
  if not my_pane or my_pane == "" or not pwsh then
    return fallback
  end
  local ok, result = pcall(vim.fn.system, {
    pwsh, "-NoProfile", "-Command",
    string.format([[
$myPane = "%s"
$offset = %d
$all = @(tmux list-panes -a -F "#{pane_id} #{window_index}")
$myWin = $null
foreach ($line in $all) {
  $parts = $line -split " "
  if ($parts[0] -eq $myPane) { $myWin = $parts[1]; break }
}
if ($myWin) {
  $winPanes = @()
  foreach ($line in $all) {
    $parts = $line -split " "
    if ($parts[1] -eq $myWin) { $winPanes += $parts[0] }
  }
  for ($i = 0; $i -lt $winPanes.Count; $i++) {
    if ($winPanes[$i] -eq $myPane) {
      Write-Output $winPanes[($i + $offset) %% $winPanes.Count]
      break
    }
  }
}
]], my_pane, offset),
  })
  if not ok or vim.v.shell_error ~= 0 then
    return fallback
  end
  local target = vim.trim(result)
  if target:match("^%%%d+$") and target ~= my_pane then
    return target
  end
  return fallback
end

--------------------------------------------------------------------------------
-- lazy.nvim プラグイン仕様
--------------------------------------------------------------------------------

function M.keys()
  return {
    { "<space>sct", ":SlimeConfigTmux<CR>", mode = "n", silent = true, desc = "Slime: tmux ターゲット設定" },
    { "<space>scn", ":SlimeConfigNeovim<CR>", mode = "n", silent = true, desc = "Slime: neovim ターゲット設定" },
    { "<space>l", mode = { "n", "x" }, desc = "Slime: 現在行 / 選択範囲を送信" },
    { "<space>cd", mode = "n", desc = "Slime: 現在の作業ディレクトリへ cd" },
    { "<space>ss", mode = "n", desc = "Slime: 送信先を一覧から選択" },
    { "<space>si", mode = "n", desc = "Slime: 割り込み (Ctrl-C) を送信" },
    { "<space>r", mode = "n", desc = "Slime: 直前の送信を再送" },
    { "<space>i", mode = "n", desc = "Slime: REPL を起動" },
    { "<space>00", mode = "n", desc = "Slime: REPL を再起動" },
    { "<space>a", mode = "n", desc = "Slime: ipython autoreload" },
    { "<space>e", mode = "n", desc = "Slime: スクリプト実行" },
    { "y<space>e", mode = "n", desc = "Slime: 実行コマンドをヤンク" },
  }
end

function M.init()
  -- プラグインロード前に設定が必要なグローバル変数
  vim.g.slime_target = "tmux"
  vim.g.slime_no_mappings = true

  -- Python / IPython 向けに bracketed paste を有効化
  local group = vim.api.nvim_create_augroup("vimSlime", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = { "python", "ipynb" },
    callback = function()
      vim.b.slime_bracketed_paste = 1
    end,
  })
  vim.api.nvim_create_autocmd("BufEnter", {
    -- ipynb はファイルタイプが json になる場合があるためパターンでも設定
    group = group,
    pattern = { "*.py", "*.ipynb" },
    callback = function()
      vim.b.slime_bracketed_paste = 1
    end,
  })
end

function M.config(opts)
  opts = opts or {}
  local is_windows = opts.windows == true
  local pwsh = nil
  if is_windows then
    pwsh = require("config.pwsh").path()
  end
  local use_psmux = is_windows and vim.fn.has("win32") == 1

  vim.g.slime_paste_file = vim.fn.tempname()
  vim.g.slime_dont_ask_default = true

  if use_psmux and vim.env.TMUX then
    if not pwsh then
      vim.notify("vim-slime: pwsh.exe が見つからないため psmux 連携を設定できません", vim.log.levels.WARN)
    else
      setup_psmux_override(pwsh)
    end
  end

  local function resolve_tmux_pane(offset)
    offset = offset or 1
    if use_psmux then
      return get_psmux_next_pane(pwsh, offset)
    end
    return ":.+" .. offset
  end

  ------------------------------------------------------------------------------
  -- ターミナルチャンネルの追跡 (neovim ターゲット用)
  ------------------------------------------------------------------------------

  local buf_channels = {}

  local function add_terminal_channel(jobid, buf)
    if type(jobid) ~= "number" or jobid <= 0 then
      return
    end
    if buf then
      buf_channels[buf] = jobid
    end
    local channels = vim.g.slime_last_channel or {}
    for _, ch in ipairs(channels) do
      if ch.jobid == jobid then
        return
      end
    end
    table.insert(channels, { jobid = jobid })
    vim.g.slime_last_channel = channels
    if vim.g.slime_target == "neovim" then
      vim.g.slime_default_config = { jobid = jobid }
    end
  end

  local function remove_terminal_channel(jobid)
    local channels = vim.g.slime_last_channel or {}
    local kept = {}
    for _, ch in ipairs(channels) do
      if ch.jobid ~= jobid then
        table.insert(kept, ch)
      end
    end
    vim.g.slime_last_channel = kept
  end

  local group = vim.api.nvim_create_augroup("nvim_slime", { clear = true })
  vim.api.nvim_create_autocmd("TermOpen", {
    group = group,
    pattern = "*",
    callback = function(ev)
      if not vim.api.nvim_buf_is_valid(ev.buf) then
        return
      end
      add_terminal_channel(vim.bo[ev.buf].channel, ev.buf)
    end,
  })
  vim.api.nvim_create_autocmd("TermClose", {
    group = group,
    pattern = "*",
    callback = function(ev)
      local jobid = buf_channels[ev.buf]
      buf_channels[ev.buf] = nil
      if not jobid and vim.api.nvim_buf_is_valid(ev.buf) then
        jobid = vim.bo[ev.buf].channel
      end
      if jobid then
        remove_terminal_channel(jobid)
      end
    end,
  })

  -- 遅延ロード時点で既に開いているターミナルを登録
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == "terminal" then
      add_terminal_channel(vim.bo[buf].channel, buf)
    end
  end

  ------------------------------------------------------------------------------
  -- tmux / neovim ターゲット設定
  ------------------------------------------------------------------------------

  local function config_tmux()
    local tmux = vim.env.TMUX
    if not tmux or tmux == "" then
      vim.notify("vim-slime: $TMUX が未設定のため tmux ターゲットを設定できません", vim.log.levels.WARN)
      return false
    end
    if vim.g.slime_target ~= "tmux" and vim.b.slime_config then
      vim.b.slime_config = nil
    end
    vim.g.slime_target = "tmux"
    vim.g.slime_default_config = {
      socket_name = vim.split(tmux, ",")[1],
      target_pane = resolve_tmux_pane(1),
    }
    local cfg = vim.b.slime_config
    if not cfg or not cfg.target_pane or cfg.target_pane == "" then
      vim.b.slime_config = vim.g.slime_default_config
    end
    return true
  end

  vim.api.nvim_create_user_command("SlimeConfigTmux", function()
    if config_tmux() then
      vim.cmd("SlimeConfig")
    end
  end, {})

  local function config_neovim()
    if vim.g.slime_target ~= "neovim" and vim.b.slime_config then
      vim.b.slime_config = nil
    end
    vim.g.slime_target = "neovim"
    vim.g.slime_input_pid = false
    vim.g.slime_suggest_default = true
    vim.g.slime_menu_config = false
    vim.g.slime_neovim_ignore_unlisted = false
    vim.g.slime_get_jobid = false

    local channels = vim.g.slime_last_channel or {}
    local last = channels[#channels]
    if last and last.jobid then
      vim.g.slime_default_config = { jobid = last.jobid }
    else
      vim.g.slime_default_config = nil
    end

    local cfg = vim.b.slime_config
    if (not cfg or not cfg.jobid or cfg.jobid == "") and vim.g.slime_default_config then
      vim.b.slime_config = vim.g.slime_default_config
    end
    return true
  end

  vim.api.nvim_create_user_command("SlimeConfigNeovim", function()
    if config_neovim() then
      vim.cmd("SlimeConfig")
    end
  end, {})

  if vim.env.TMUX then
    config_tmux()
  else
    config_neovim()
  end

  ------------------------------------------------------------------------------
  -- 送信ヘルパー
  ------------------------------------------------------------------------------

  local line_prefix = use_psmux and "" or CTRL_U

  local function slime_send(text)
    local ok, err = pcall(vim.fn["slime#send"], text)
    if not ok then
      vim.notify("vim-slime: 送信に失敗しました: " .. tostring(err), vim.log.levels.ERROR)
    end
  end

  -- bracketed paste を一時無効化してシェルコマンドや制御文字を送る
  local function slime_send_raw(text)
    local saved = vim.b.slime_bracketed_paste
    vim.b.slime_bracketed_paste = 0
    slime_send(text)
    vim.b.slime_bracketed_paste = saved
  end

  -- カウント付きで送信先を一時的に切り替えて fn を実行する
  -- 例: 2<Space>l → tmux なら +2 のペイン、neovim なら 2 番目のターミナルに送信
  local function with_count_target(fn, count)
    count = count or vim.v.count
    if count == 0 then
      return fn()
    end
    local saved = vim.b.slime_config
    if vim.g.slime_target == "tmux" then
      local tmux = vim.env.TMUX
      if not tmux or tmux == "" then
        vim.notify("vim-slime: $TMUX が未設定です", vim.log.levels.WARN)
        return
      end
      vim.b.slime_config = {
        socket_name = vim.split(tmux, ",")[1],
        target_pane = resolve_tmux_pane(count),
      }
    else
      local channels = vim.g.slime_last_channel or {}
      local ch = channels[count]
      if not ch then
        vim.notify(string.format("vim-slime: %d 番目のターミナルがありません", count), vim.log.levels.WARN)
        return
      end
      vim.b.slime_config = { jobid = ch.jobid }
    end
    local ok, err = pcall(fn)
    vim.b.slime_config = saved
    if not ok then
      vim.notify("vim-slime: 送信に失敗しました: " .. tostring(err), vim.log.levels.ERROR)
    end
  end

  -- 直前送信の再送用 (<Space>r)
  local last_send = nil

  local function send_and_remember(fn, count)
    last_send = fn
    with_count_target(fn, count)
  end

  -- 行リストを送信する (複数行の場合は Python/IPython のブロック確定用に空行を追加送信)
  local function send_lines(lines, count)
    if #lines == 0 then
      return
    end
    local text = table.concat(lines, "\n") .. "\n"
    local is_multiline = #lines > 1
    send_and_remember(function()
      slime_send(text)
      if is_multiline then
        slime_send("\n\n")
      end
    end, count)
  end

  -- 行の表示幅 (タブ・マルチバイト文字を考慮)
  local function line_display_width(lnum)
    return vim.fn.virtcol({ lnum, "$" }) - 1
  end

  -- 矩形選択 (<C-v>) の範囲を文字列リストとして取得する
  local function get_block_lines(p1, p2)
    local l1, l2 = math.min(p1[2], p2[2]), math.max(p1[2], p2[2])
    local left_col = math.min(vim.fn.virtcol("v", true)[1], vim.fn.virtcol(".", true)[1])
    local rtype = VISUAL_BLOCK

    -- $ で行末まで拡張している場合、カーソル行より長い行が途中で切れないよう幅を指定する
    if vim.fn.winsaveview().curswant == vim.v.maxcol then
      local max_w = 0
      for l = l1, l2 do
        max_w = math.max(max_w, line_display_width(l))
      end
      rtype = VISUAL_BLOCK .. math.max(1, max_w - left_col + 1)
    end

    local lines = vim.fn.getregion(p1, p2, { type = rtype })
    -- 矩形の左端より短い行 (空行など) は getregion がスペースで埋めるため空文字に戻す
    for i = 1, #lines do
      if line_display_width(l1 + i - 1) < left_col then
        lines[i] = ""
      end
    end
    return lines
  end

  -- 現在のビジュアル選択範囲 (v / V / <C-v>) を文字列リストとして取得する
  local function get_visual_lines()
    local mode = vim.fn.mode()
    if mode == VISUAL_BLOCK then
      return get_block_lines(vim.fn.getpos("v"), vim.fn.getpos("."))
    end
    if mode == "v" or mode == "V" then
      return vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = mode })
    end
    local vmode = vim.fn.visualmode()
    if vmode == "" then
      return vim.fn.getline(vim.fn.line("'<"), vim.fn.line("'>"))
    end
    return vim.fn.getregion(vim.fn.getpos("'<"), vim.fn.getpos("'>"), { type = vmode })
  end

  ------------------------------------------------------------------------------
  -- 基本アクション
  ------------------------------------------------------------------------------

  local function send_current_line()
    send_lines({ vim.fn.getline(".") })
  end

  local function send_selection()
    local count = vim.v.count
    local lines = get_visual_lines()
    vim.cmd("silent normal! " .. ESC) -- ビジュアルを抜けて '< '> を確定
    send_lines(lines, count)
  end

  local function send_cd()
    local cmd = "cd " .. vim.fn.shellescape(vim.fn.getcwd()) .. "\n"
    with_count_target(function()
      slime_send_raw(line_prefix .. cmd)
    end)
  end

  local function resend_last()
    if not last_send then
      vim.notify("vim-slime: 再送する送信履歴がありません", vim.log.levels.WARN)
      return
    end
    with_count_target(last_send)
  end

  local function send_interrupt()
    with_count_target(function()
      slime_send_raw(CTRL_C)
    end)
  end

  local function pick_target()
    if vim.g.slime_target == "tmux" then
      local tmux = vim.env.TMUX
      if not tmux or tmux == "" then
        vim.notify("vim-slime: $TMUX が未設定です", vim.log.levels.WARN)
        return
      end
      local list_cmd
      if use_psmux then
        if not pwsh then
          vim.notify("vim-slime: pwsh.exe が見つかりません", vim.log.levels.WARN)
          return
        end
        list_cmd = {
          pwsh, "-NoProfile", "-Command",
          'tmux list-panes -a -F "#{pane_id}`t#{session_name}:#{window_index}.#{pane_index}`t#{pane_current_command}"',
        }
      else
        list_cmd = {
          "tmux", "list-panes", "-a", "-F",
          "#{pane_id}\t#{session_name}:#{window_index}.#{pane_index}\t#{pane_current_command}",
        }
      end
      local panes = vim.fn.systemlist(list_cmd)
      if vim.v.shell_error ~= 0 or #panes == 0 then
        vim.notify("vim-slime: ペイン一覧を取得できません", vim.log.levels.WARN)
        return
      end
      vim.ui.select(panes, {
        prompt = "送信先ペインを選択",
        format_item = function(line)
          return (line:gsub("\t", "  "))
        end,
      }, function(choice)
        if not choice then
          return
        end
        local pane_id = vim.split(choice, "\t")[1]
        vim.b.slime_config = { socket_name = vim.split(tmux, ",")[1], target_pane = pane_id }
        vim.notify("vim-slime: 送信先を " .. pane_id .. " に設定しました")
      end)
    else
      local channels = vim.g.slime_last_channel or {}
      if #channels == 0 then
        vim.notify("vim-slime: 送信先のターミナルがありません", vim.log.levels.WARN)
        return
      end
      local function label(ch)
        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
          if vim.api.nvim_buf_is_loaded(buf)
              and vim.bo[buf].buftype == "terminal"
              and vim.bo[buf].channel == ch.jobid then
            return string.format("%d: %s", ch.jobid, vim.api.nvim_buf_get_name(buf))
          end
        end
        return tostring(ch.jobid)
      end
      vim.ui.select(channels, {
        prompt = "送信先ターミナルを選択",
        format_item = label,
      }, function(choice)
        if not choice then
          return
        end
        vim.b.slime_config = { jobid = choice.jobid }
        vim.notify("vim-slime: 送信先を jobid " .. choice.jobid .. " に設定しました")
      end)
    end
  end

  ------------------------------------------------------------------------------
  -- REPL・スクリプト実行
  ------------------------------------------------------------------------------

  local function is_python()
    local ft = vim.bo.filetype
    return ft == "python" or ft == "ipynb"
  end

  -- ファイルタイプごとの REPL 起動・終了コマンド
  -- 終了コマンドはシェル側で誤爆してもシェル自体を閉じないものを使う (%exit / .exit / :quit)
  local function get_repl_spec()
    local ft = vim.bo.filetype
    if ft == "python" or ft == "ipynb" then
      return { start = IPYTHON_START_CMD, quit = "%exit" }
    elseif ft == "javascript" or ft == "javascriptreact" then
      return { start = "node", quit = ".exit" }
    elseif ft == "typescript" or ft == "typescriptreact" then
      local start = vim.fn.executable("tsx") == 1 and "tsx" or "node"
      return { start = start, quit = ".exit" }
    elseif ft == "go" then
      return { start = "gore", quit = ":quit" }
    end
    return nil
  end

  local function repl_start()
    local spec = get_repl_spec()
    if not spec then
      vim.notify("vim-slime: このファイルタイプに対応する REPL がありません (" .. vim.bo.filetype .. ")", vim.log.levels.WARN)
      return
    end
    with_count_target(function()
      slime_send_raw(line_prefix .. spec.start .. "\n")
    end)
  end

  local function repl_restart()
    local spec = get_repl_spec()
    if not spec then
      vim.notify("vim-slime: このファイルタイプに対応する REPL がありません (" .. vim.bo.filetype .. ")", vim.log.levels.WARN)
      return
    end
    local count = vim.v.count
    with_count_target(function()
      slime_send_raw(line_prefix .. spec.quit .. "\n")
    end, count)
    -- 終了処理の完了を待ってから再起動する
    vim.defer_fn(function()
      with_count_target(function()
        slime_send_raw(line_prefix .. spec.start .. "\n")
      end, count)
    end, 300)
  end

  local function ipython_autoreload()
    if not is_python() then
      vim.notify("vim-slime: ipython autoreload は Python ファイル専用です", vim.log.levels.WARN)
      return
    end
    with_count_target(function()
      slime_send_raw(line_prefix .. "%autoreload\n")
    end)
  end

  local function get_ts_runner()
    if vim.fn.executable("tsx") == 1 then
      return "tsx"
    elseif vim.fn.executable("ts-node") == 1 then
      return "ts-node"
    end
    return "node"
  end

  local function get_html_runner()
    if is_windows then
      return "start"
    elseif vim.fn.has("mac") == 1 then
      return "open"
    elseif vim.fn.executable("google-chrome") == 1 then
      return "google-chrome"
    end
    return "xdg-open"
  end

  local runners = {
    ruby = "ruby",
    python = "python",
    perl = "perl",
    html = get_html_runner,
    javascript = "node",
    typescript = get_ts_runner,
    markdown = "md-to-pdf",
    go = "go run",
  }

  local function get_run_command()
    local ft = vim.bo.filetype
    if ft == "rust" then
      return "clear; cargo run"
    end
    local runner = runners[ft]
    if type(runner) == "function" then
      runner = runner()
    end
    if not runner then
      return ""
    end
    local file = vim.fn.bufname("%")
    if file == "" then
      return ""
    end
    return "clear; " .. runner .. " " .. vim.fn.shellescape(file)
  end

  local function run_script()
    local cmd = get_run_command()
    if cmd == "" then
      vim.notify("vim-slime: このバッファの実行コマンドがありません", vim.log.levels.WARN)
      return
    end
    if vim.bo.modified and vim.fn.bufname("%") ~= "" then
      vim.cmd("silent update")
    end
    send_and_remember(function()
      slime_send_raw(line_prefix .. cmd .. "\n")
    end)
  end

  local function yank_run_command()
    local cmd = get_run_command()
    if cmd == "" then
      vim.notify("vim-slime: このバッファの実行コマンドがありません", vim.log.levels.WARN)
      return
    end
    vim.fn.setreg('"', cmd)
    vim.fn.setreg("+", cmd)
    vim.notify("Yanked: " .. cmd)
  end

  ------------------------------------------------------------------------------
  -- キーマップ登録
  ------------------------------------------------------------------------------

  vim.keymap.set("n", "<Space>l", send_current_line, { silent = true, desc = "Slime: 現在行を送信 (N<Space>l で +N ペイン)" })
  vim.keymap.set("x", "<Space>l", send_selection, { silent = true, desc = "Slime: 選択範囲を送信 (v/V/矩形、N<Space>l で +N ペイン)" })
  vim.keymap.set("n", "<Space>cd", send_cd, { silent = true, desc = "Slime: 現在の作業ディレクトリへ cd (N<Space>cd で +N ペイン)" })
  vim.keymap.set("n", "<Space>ss", pick_target, { silent = true, desc = "Slime: 送信先を一覧から選択" })
  vim.keymap.set("n", "<Space>si", send_interrupt, { silent = true, desc = "Slime: 割り込み (Ctrl-C) を送信 (N<Space>si で +N ペイン)" })
  vim.keymap.set("n", "<Space>r", resend_last, { silent = true, desc = "Slime: 直前の送信を再送 (N<Space>r で +N ペイン)" })
  vim.keymap.set("n", "<Space>i", repl_start, { silent = true, desc = "Slime: REPL を起動 (N<Space>i で +N ペイン)" })
  vim.keymap.set("n", "<Space>00", repl_restart, { silent = true, desc = "Slime: REPL を再起動 (N<Space>00 で +N ペイン)" })
  vim.keymap.set("n", "<Space>a", ipython_autoreload, { silent = true, desc = "Slime: ipython autoreload (N<Space>a で +N ペイン)" })
  vim.keymap.set("n", "<Space>e", run_script, { silent = true, desc = "Slime: スクリプト実行 (N<Space>e で +N ペイン)" })
  vim.keymap.set("n", "y<Space>e", yank_run_command, { silent = true, desc = "Slime: 実行コマンドをヤンク" })
end

function M.spec(opts)
  return {
    {
      "jpalardy/vim-slime",
      branch = "main",
      lazy = true,
      event = {
        "TermOpen",
      },
      cmd = {
        "SlimeConfig",
        "SlimeConfigTmux",
        "SlimeConfigNeovim",
        "SlimeSendCurrentLine",
        "SlimeSend",
        "SlimeSend1",
        "SlimeSend0",
      },
      keys = M.keys(),
      init = M.init,
      config = function()
        M.config(opts)
      end,
    },
  }
end

return M

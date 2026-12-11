-- UltiSnips のスニペットを Snacks.picker で検索・展開するヘルパー (旧 fzf-lua 版の移植)
local M = {}

local function query_ultisnips()
  vim.fn["UltiSnips#SnippetsInCurrentScope"](1)
  local list = {}
  local max_len = 4
  ---@diagnostic disable-next-line: undefined-field
  for trigger, info in pairs(vim.g.current_ulti_dict_info or {}) do
    if not trigger:find("^%u") then
      local desc = (info.description and info.description ~= "") and info.description or "..."
      max_len = math.max(max_len, #trigger)
      table.insert(list, {
        trigger = trigger,
        desc = desc,
        location = info.location or "",
      })
    end
  end

  table.sort(list, function(a, b)
    return a.trigger < b.trigger
  end)

  local items = {}
  for _, entry in ipairs(list) do
    local padded = entry.trigger .. string.rep(" ", max_len - #entry.trigger)
    table.insert(items, {
      text = string.format("%s : %s [ultisnips]", padded, entry.desc),
      trigger = entry.trigger,
      preview = {
        text = string.format("Trigger: %s\nDescription: %s\nLocation: %s", entry.trigger, entry.desc, entry.location),
        ft = "text",
      },
    })
  end
  return items
end

local function expand_ultisnips(trigger)
  if not trigger or trigger == "" then
    return
  end
  vim.cmd("redraw")
  if vim.fn.mode(1):find("!") then
    local keys = vim.api.nvim_replace_termcodes("<right>" .. trigger .. "<c-r>=UltiSnips#ExpandSnippet()<cr>", true, false, true)
    vim.api.nvim_feedkeys(keys, "!", false)
  else
    local keys = vim.api.nvim_replace_termcodes("a" .. trigger .. "<c-r>=UltiSnips#ExpandSnippet()<cr>", true, false, true)
    vim.api.nvim_feedkeys(keys, "!", false)
  end
end

function M.pick()
  if vim.fn.exists(":UltiSnipsEdit") ~= 2 then
    vim.notify("UltiSnips is not loaded", vim.log.levels.ERROR)
    return
  end

  local items = query_ultisnips()
  if #items == 0 then
    vim.notify("No snippets available in current scope", vim.log.levels.INFO)
    return
  end

  Snacks.picker.pick({
    title = "Snippets (UltiSnips)",
    items = items,
    format = "text",
    preview = "preview",
    confirm = function(picker, item)
      picker:close()
      if item and item.trigger then
        vim.schedule(function()
          expand_ultisnips(item.trigger)
        end)
      end
    end,
  })
end

function M.setup()
  vim.api.nvim_create_user_command("SnacksSnippets", M.pick, { desc = "Pick UltiSnips snippet" })
  vim.api.nvim_create_user_command("FzfSnippets", M.pick, { desc = "Pick UltiSnips snippet (compat)" })
  vim.keymap.set("n", ";fs", M.pick, { noremap = true, silent = true, desc = "Pick UltiSnips snippet" })
end

return M

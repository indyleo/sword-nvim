-- lua/sword/core.lua
local M = {}

local groups = require "sword.groups"
local signs = require "sword.signs"
local casing = require "sword.casing"
local case = require "sword.case"

M.popup_timeout = 1000
M.suppress_popup = false
M.last_operation = nil
M.last_tick = nil
M.last_op_buf = nil
M.log = {}
local MAX_LOG = 20

local symbol_tokens = nil

-- 💬 Popup helper (safe; falls back to notify)
function M.show_popup(msg)
  if M.suppress_popup then
    return
  end
  local timeout = M.popup_timeout or 1000
  local ok = pcall(function()
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, { msg })
    local width = vim.fn.strdisplaywidth(msg) + 2
    local row = 1
    if vim.fn.winline() > vim.o.lines - 4 then
      row = -1
    end
    local opts = {
      relative = "cursor",
      row = row,
      col = 1,
      width = width,
      height = 1,
      style = "minimal",
      border = "rounded",
      noautocmd = true,
    }
    local win = vim.api.nvim_open_win(buf, false, opts)
    vim.api.nvim_set_option_value("winhl", "Normal:MoreMsg", { win = win })
    vim.defer_fn(function()
      if vim.api.nvim_win_is_valid(win) then
        pcall(vim.api.nvim_win_close, win, true)
      end
    end, timeout)
  end)
  if not ok then
    if vim.notify then
      vim.notify(msg, vim.log.levels.INFO)
    else
      print(msg)
    end
  end
end

-- 🔁 Repeat gating
function M.should_repeat()
  return M.last_operation ~= nil
    and M.last_tick ~= nil
    and M.last_tick == vim.api.nvim_buf_get_changedtick(0)
    and M.last_op_buf == vim.api.nvim_get_current_buf()
end

function M.push_log(entry)
  table.insert(M.log, 1, entry)
  while #M.log > MAX_LOG do
    table.remove(M.log)
  end
end

function M.get_log()
  return M.log
end

local function record(optype, name, before, after, reverse, steps)
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  M.last_operation = { type = optype, reverse = reverse, steps = steps }
  M.last_tick = vim.api.nvim_buf_get_changedtick(0)
  M.last_op_buf = vim.api.nvim_get_current_buf()
  M.push_log { row = row, col = col, before = before, after = after, op = name }
end

-- 🔍 Precompute flat symbol list (longest first)
function M.refresh_symbols()
  symbol_tokens = {}
  for _, group in ipairs(groups.get()) do
    for idx, token in ipairs(group.items) do
      if token:match "[^%w_]" then
        table.insert(symbol_tokens, { token = token, group = group, idx = idx })
      end
    end
  end
  table.sort(symbol_tokens, function(a, b)
    return #a.token > #b.token
  end)
end

local function get_symbol_at_cursor(line, col, list)
  local cursor = col + 1
  for _, entry in ipairs(list) do
    local start_search = 1
    while true do
      local s, e = line:find(entry.token, start_search, true)
      if not s then
        break
      end
      if cursor >= s and cursor <= e then
        return { group = entry.group, idx = entry.idx, text = entry.token, start_col = s, end_col = e }
      end
      start_search = e + 1
    end
  end
  return nil
end

-- mode: "word" (default, [%w_]) | "identifier" (also kebab, keeps '-' inside alnum)
local function get_identifier_at_cursor(mode)
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  if #line == 0 then
    return "", 0, 0, row, line
  end
  local cursor = col + 1

  local class
  if mode == "identifier" then
    class = "[%w_%-]"
  else
    class = "[%w_]"
  end

  local ch = line:sub(cursor, cursor)
  if not ch:match(class) then
    if mode == "identifier" and ch == "-" then
      local l = line:sub(cursor - 1, cursor - 1)
      local r = line:sub(cursor + 1, cursor + 1)
      if not (l:match "[%w_]" and r:match "[%w_]") then
        return "", 0, 0, row, line
      end
    else
      return "", 0, 0, row, line
    end
  end

  local s, e = cursor, cursor
  while s > 1 and line:sub(s - 1, s - 1):match(class) do
    s = s - 1
  end
  while e < #line and line:sub(e + 1, e + 1):match(class) do
    e = e + 1
  end

  if mode == "identifier" then
    while s < e and line:sub(s, s) == "-" do
      s = s + 1
    end
    while e > s and line:sub(e, e) == "-" do
      e = e - 1
    end
  end

  return line:sub(s, e), s, e, row, line
end

-- ==========================================
-- 1. Standard Swap (Groups, Words, Symbols)
-- ==========================================
function M.replace(reverse, steps)
  steps = steps or 1
  if steps < 1 then
    steps = 1
  end
  if not symbol_tokens then
    M.refresh_symbols()
  end

  local replacement_groups = groups.get()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local direction = reverse and -1 or 1

  -- A. Priority: Symbols (<=, [ ], !=)
  local sym = get_symbol_at_cursor(line, col, symbol_tokens)
  if sym then
    local n = #sym.group.items
    local next_idx = ((sym.idx - 1 + direction * steps) % n) + 1
    local replacement = sym.group.items[next_idx]
    local new_line = line:sub(1, sym.start_col - 1) .. replacement .. line:sub(sym.end_col + 1)
    pcall(vim.cmd, "undojoin")
    vim.api.nvim_set_current_line(new_line)
    record("replace", "swap", sym.text, replacement, reverse, steps)
    local label = sym.group.label or "Symbol"
    M.show_popup(label .. " → " .. replacement)
    return true
  end

  -- B. Priority: Words
  local word, s, e = get_identifier_at_cursor "word"
  if word == "" then
    M.last_operation = nil
    print "No item under cursor"
    return false
  end

  local found_group, found_idx
  for _, group in ipairs(replacement_groups) do
    for idx, token in ipairs(group.items) do
      if token:lower() == word:lower() then
        found_group = group
        found_idx = idx
        break
      end
    end
    if found_group then
      break
    end
  end

  if not found_group then
    M.last_operation = nil
    print("No replacement found for: " .. word)
    return false
  end

  local n = #found_group.items
  local next_idx = ((found_idx - 1 + direction * steps) % n) + 1
  local replacement = casing.match_case(word, found_group.items[next_idx])
  local new_line = line:sub(1, s - 1) .. replacement .. line:sub(e + 1)
  pcall(vim.cmd, "undojoin")
  vim.api.nvim_set_current_line(new_line)
  record("replace", "swap", word, replacement, reverse, steps)
  local label = found_group.label or "Swap"
  M.show_popup(label .. " → " .. replacement)
  return true
end

-- ==========================================
-- 2. Sign Swap (Numbers, ++, --)
-- ==========================================
local NUMBER_PATTERNS = {
  "%-?0[xX]%x+",
  "%-?0[bB][01]+",
  "%-?0[oO]%d+",
  "%-?%d+%.?%d*[%a]*",
}

local function find_number_at_cursor(line, col)
  local cursor = col + 1
  local best = nil
  for _, pat in ipairs(NUMBER_PATTERNS) do
    local start = 1
    while true do
      local s, e = line:find(pat, start)
      if not s then
        break
      end
      if cursor >= s and cursor <= e then
        local pre = s > 1 and line:sub(s - 1, s - 1) or ""
        -- Reject fragments embedded inside an identifier (e.g. foo2bar)
        if not (pre ~= "" and pre:match "[%w_]") then
          if not best or (e - s) > (best.e - best.s) then
            best = { s = s, e = e, text = line:sub(s, e) }
          end
        end
      end
      start = e + 1
    end
  end
  return best
end

local function find_op_at_cursor(line, col, ops)
  local cursor = col + 1
  local best = nil
  for _, op in ipairs(ops) do
    local start = 1
    while true do
      local s, e = line:find(op, start, true)
      if not s then
        break
      end
      if cursor >= s and cursor <= e then
        if not best or (e - s) > (best.e - best.s) then
          best = { s = s, e = e, text = op }
        end
      end
      start = e + 1
    end
  end
  return best
end

function M.change_sign()
  local _, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()

  -- A. ++ / -- (find the occurrence overlapping the cursor)
  local op = find_op_at_cursor(line, col, { "++", "--" })
  if op then
    local replacement = signs.toggle_sign(op.text)
    local new_line = line:sub(1, op.s - 1) .. replacement .. line:sub(op.e + 1)
    pcall(vim.cmd, "undojoin")
    vim.api.nvim_set_current_line(new_line)
    record("change_sign", "sign", op.text, replacement)
    M.show_popup("Sign → " .. replacement)
    return true
  end

  -- B. Numbers (full literal via regex)
  local num = find_number_at_cursor(line, col)
  if num then
    local toggled = signs.toggle_sign(num.text)
    if toggled then
      local new_line = line:sub(1, num.s - 1) .. toggled .. line:sub(num.e + 1)
      pcall(vim.cmd, "undojoin")
      vim.api.nvim_set_current_line(new_line)
      record("change_sign", "sign", num.text, toggled)
      M.show_popup("Sign → " .. toggled)
      return true
    end
  end

  M.last_operation = nil
  print "No sign/number found"
  return false
end

-- ==========================================
-- 3. Case Cycling
-- ==========================================
function M.case_cycle(reverse, is_visual, steps)
  steps = steps or 1
  if steps < 1 then
    steps = 1
  end
  local filetype = vim.bo.filetype
  if reverse == nil then
    reverse = false
  end

  if is_visual then
    local start_pos = vim.fn.getpos "'<"
    local end_pos = vim.fn.getpos "'>"
    local start_row, start_col = start_pos[2], start_pos[3]
    local end_row, end_col = end_pos[2], end_pos[3]

    if start_row > end_row or (start_row == end_row and start_col > end_col) then
      start_row, end_row = end_row, start_row
      start_col, end_col = end_col, start_col
    end

    local lines = vim.api.nvim_buf_get_lines(0, start_row - 1, end_row, false)
    local changed = false

    for i, line in ipairs(lines) do
      local row = start_row + i - 1
      local from_col = (row == start_row) and start_col or 1
      local to_col = (row == end_row) and end_col or #line

      if from_col < 1 then
        from_col = 1
      end
      if to_col > #line then
        to_col = #line
      end

      if to_col >= from_col then
        local segment = line:sub(from_col, to_col)
        local swapped = case.cycle_case(segment, filetype, reverse, steps)
        if swapped ~= segment then
          lines[i] = line:sub(1, from_col - 1) .. swapped .. line:sub(to_col + 1)
          changed = true
        end
      end
    end

    if changed then
      pcall(vim.cmd, "undojoin")
      vim.api.nvim_buf_set_lines(0, start_row - 1, end_row, false, lines)
      record("case_cycle", "case", "<visual>", "<visual>", reverse, steps)
      M.show_popup "Case → cycled"
      pcall(vim.cmd, "normal! gv")
      return true
    end
    return false
  end

  local word, s, e, _, line = get_identifier_at_cursor "identifier"
  if word == "" then
    M.last_operation = nil
    return false
  end

  local swapped = case.cycle_case(word, filetype, reverse, steps)
  if swapped ~= word then
    local new_line = line:sub(1, s - 1) .. swapped .. line:sub(e + 1)
    pcall(vim.cmd, "undojoin")
    vim.api.nvim_set_current_line(new_line)
    record("case_cycle", "case", word, swapped, reverse, steps)
    M.show_popup("Case → " .. swapped)
    return true
  end
  return false
end

-- ==========================================
-- 4. Pick (used by :SwapPick)
-- ==========================================
function M.replace_picked(token)
  local line = vim.api.nvim_get_current_line()
  local word, s, e = get_identifier_at_cursor "word"
  if word == "" then
    print "No word under cursor"
    return false
  end
  local replacement = casing.match_case(word, token)
  local new_line = line:sub(1, s - 1) .. replacement .. line:sub(e + 1)
  pcall(vim.cmd, "undojoin")
  vim.api.nvim_set_current_line(new_line)
  record("replace", "pick", word, replacement, false, 1)
  M.show_popup("Pick → " .. replacement)
  return true
end

-- ==========================================
-- 5. Repeat last
-- ==========================================
function M.repeat_last()
  if not M.last_operation then
    return
  end
  if M.last_operation.type == "replace" then
    M.replace(M.last_operation.reverse, M.last_operation.steps)
  elseif M.last_operation.type == "change_sign" then
    M.change_sign()
  elseif M.last_operation.type == "case_cycle" then
    M.case_cycle(M.last_operation.reverse, false, M.last_operation.steps)
  end
end

return M

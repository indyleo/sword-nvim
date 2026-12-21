-- lua/sword/test.lua
local M = {}

local case = require "sword.case"
local casing = require "sword.casing"
local signs = require "sword.signs"
local groups = require "sword.groups"

local case_tests = {
  "myvariable",
  "myVariable",
  "MyVariable",
  "my_variable",
  "MY_VARIABLE",
  "my-variable",
  "MY-VARIABLE",
  "MyXMLParser",
  "HTTPRequest",
  "id2Name",
  "userID",
  "file_v2",
  "count",
  "IOError",
  "URLParser",
  "my2Var",
  "MY2_VAR",
  "HTTP",
}

local swap_tests = {
  "true",
  "True",
  "FALSE",
  "false,",
  "(False)",
  "yes;",
  "off)",
  "-3.14",
  "0xFF",
  "++",
  "--",
  "north",
  "west",
}

local function section(title)
  print(("\n==== %s ===="):format(title))
end

local function eq(actual, expected, msg)
  if actual ~= expected then
    error(("FAIL %s: expected %q, got %q"):format(msg, tostring(expected), tostring(actual)))
  end
end

local function seq_eq(actual, expected, msg)
  if #actual ~= #expected then
    error(("FAIL %s: length %d ~= %d (%s)"):format(msg, #actual, #expected, table.concat(actual, ",")))
  end
  for i = 1, #actual do
    if actual[i] ~= expected[i] then
      error(("FAIL %s: [%d] expected %q got %q"):format(msg, i, expected[i], actual[i]))
    end
  end
end

function M.case_test()
  section "CASE CYCLING"
  local lang = "default"
  for _, word in ipairs(case_tests) do
    print("→ Original:", word)
    local current = word
    local seen = {}
    for i = 1, 8 do
      current = case.cycle_case(current, lang, false)
      if seen[current] then
        break
      end
      seen[current] = true
      print(("   [%d] %s"):format(i, current))
    end
  end
end

function M.swap_test()
  section "REPLACEMENT / SIGN TOGGLE"
  local replacement_groups = groups.get()

  for _, word in ipairs(swap_tests) do
    local toggled = signs.toggle_sign(word)
    if toggled then
      print(("→ Sign toggle: %s → %s"):format(word, toggled))
    else
      local found_group, found_idx
      local stripped = (word:lower():gsub("%p", ""))
      for _, group in ipairs(replacement_groups) do
        for idx, token in ipairs(group.items) do
          if token:lower() == stripped then
            found_group = group
            found_idx = idx
            break
          end
        end
        if found_group then
          break
        end
      end

      if found_group then
        local next_idx = (found_idx % #found_group.items) + 1
        local replacement_raw = found_group.items[next_idx]
        local replacement = casing.match_case(word, replacement_raw)
        print(("→ Swap: %s → %s"):format(word, replacement))
      else
        print(("→ No group match: %s"):format(word))
      end
    end
  end
end

-- ✅ Unit assertions (headless-friendly)
function M.assertions()
  pcall(function()
    require("sword").setup { mappings = false, popup_timeout = 100 }
  end)

  -- detect_style
  eq(case.detect_style "my2Var", "camelCase", "detect my2Var")
  eq(case.detect_style "MY2_VAR", "SCREAM_CASE", "detect MY2_VAR")
  eq(case.detect_style "HTTP", "SCREAM_CASE", "detect HTTP")
  eq(case.detect_style "my-variable", "kebab-case", "detect my-variable")
  eq(case.detect_style "MY-VARIABLE", "COBOL-CASE", "detect MY-VARIABLE")

  -- split_words
  seq_eq(case.split_words "ABC123def", { "abc", "123", "def" }, "split ABC123def")
  seq_eq(case.split_words "HTTPRequest", { "http", "request" }, "split HTTPRequest")
  seq_eq(case.split_words "XMLParser", { "xml", "parser" }, "split XMLParser")
  seq_eq(case.split_words "file_v2", { "file", "v2" }, "split file_v2")

  -- toggle_sign
  eq(signs.toggle_sign "-3.14", "3.14", "toggle -3.14")
  eq(signs.toggle_sign "3.14", "-3.14", "toggle 3.14")
  eq(signs.toggle_sign "0xFF", "-0xFF", "toggle 0xFF")
  eq(signs.toggle_sign "-0xFF", "0xFF", "toggle -0xFF")
  eq(signs.toggle_sign "0XFF", "-0XFF", "toggle 0XFF")
  eq(signs.toggle_sign "0b1010", "-0b1010", "toggle 0b1010")
  eq(signs.toggle_sign "0", "0", "toggle 0")
  eq(signs.toggle_sign "-0", "0", "toggle -0")
  eq(signs.toggle_sign "++", "--", "toggle ++")
  eq(signs.toggle_sign "--", "++", "toggle --")
  eq(signs.toggle_sign "nope", nil, "toggle nope")

  M.integration()

  print "All sword assertions passed"
end

-- ✅ Integration tests using a scratch buffer
function M.integration()
  local core = require "sword.core"
  local buf = vim.api.nvim_create_buf(false, true)
  local prev_buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_set_current_buf(buf)

  -- change_sign: float, cursor on '1'
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "-3.14" })
  vim.api.nvim_win_set_cursor(0, { 1, 3 })
  core.change_sign()
  eq(vim.api.nvim_get_current_line(), "3.14", "change_sign -3.14 (cursor on 1)")

  -- change_sign: second ++ only
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "i++ j++" })
  vim.api.nvim_win_set_cursor(0, { 1, 5 }) -- on first '+' of second ++ (0-based)
  core.change_sign()
  eq(vim.api.nvim_get_current_line(), "i++ j--", "change_sign second ++ only")

  -- change_sign: cursor on '.'
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "-3.14" })
  vim.api.nvim_win_set_cursor(0, { 1, 2 })
  core.change_sign()
  eq(vim.api.nvim_get_current_line(), "3.14", "change_sign cursor on dot")

  -- case_cycle visual multi-line
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "my_var", "my_var2" })
  vim.fn.setpos("'<", { 0, 1, 1, 0 })
  vim.fn.setpos("'>", { 0, 2, 7, 0 })
  core.case_cycle(false, true)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  eq(lines[1], "MY_VAR", "visual multi-line line 1")
  eq(lines[2], "MY_VAR2", "visual multi-line line 2")

  -- case_cycle kebab whole identifier
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "my-variable" })
  vim.api.nvim_win_set_cursor(0, { 1, 5 }) -- on 'a' of variable
  vim.bo.filetype = "lua"
  core.case_cycle(false, false)
  eq(vim.api.nvim_get_current_line(), "myVariable", "kebab cycles as whole")

  vim.bo.filetype = ""
  vim.api.nvim_set_current_buf(prev_buf)
  pcall(vim.api.nvim_buf_delete, buf, { force = true })
end

function M.benchmark(iterations)
  iterations = iterations or 10000
  print(("\n==== BENCHMARK (%d iterations) ===="):format(iterations))

  local core = require "sword.core"
  local start_time = vim.loop.hrtime()

  local words = {
    "true",
    "false",
    "MyVariable",
    "my_variable",
    "HTTPRequest",
    "snake_case",
    "kebab-case",
    "SCREAM_CASE",
    "file_v2",
    "off",
  }
  local langs = { "lua", "python", "javascript", "rust", "default" }

  for i = 1, iterations do
    local word = words[(i % #words) + 1]
    local lang = langs[(i % #langs) + 1]
    case.cycle_case(word, lang, false)
  end

  for i = 1, iterations do
    local word = words[(i % #words) + 1]
    signs.toggle_sign(word)
  end

  local elapsed = (vim.loop.hrtime() - start_time) / 1e6
  local per_op = elapsed / (iterations * 2)
  print(("cycle_case + toggle_sign: %.1f ms total (%.4f ms/op)"):format(elapsed, per_op))

  -- Benchmark core.replace (word-heavy and symbol-heavy lines)
  local buf = vim.api.nvim_create_buf(false, true)
  local prev_buf = vim.api.nvim_get_current_buf()
  vim.api.nvim_set_current_buf(buf)
  local line = "local result = a == b and foo <= bar or not true -- check [ ] and [x] here"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { line })
  core.suppress_popup = true
  local t0 = vim.loop.hrtime()
  for i = 1, iterations do
    vim.api.nvim_win_set_cursor(0, { 1, (i % #line) })
    core.replace(false)
  end
  local t1 = vim.loop.hrtime()
  core.suppress_popup = false
  local r_ms = (t1 - t0) / 1e6
  print(("core.replace: %.1f ms total (%.4f ms/op)"):format(r_ms, r_ms / iterations))

  vim.api.nvim_set_current_buf(prev_buf)
  pcall(vim.api.nvim_buf_delete, buf, { force = true })

  local msg = ("Sword benchmark done: cycle=%.4fms/op replace=%.4fms/op"):format(per_op, r_ms / iterations)
  local ok, core2 = pcall(require, "sword.core")
  if ok and core2.show_popup then
    core2.show_popup(msg)
  else
    print(msg)
  end
end

function M.all()
  M.case_test()
  M.swap_test()
  M.assertions()
end

return M

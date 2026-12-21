-- lua/sword/case.lua
local M = {}

if not vim.tbl_indexof then
  function vim.tbl_indexof(tbl, val)
    for i, v in ipairs(tbl) do
      if v == val then
        return i
      end
    end
  end
end

local preferred = {
  lua = { "snake_case", "camelCase", "PascalCase", "SCREAM_CASE" },
  javascript = { "camelCase", "PascalCase", "snake_case" },
  typescript = { "camelCase", "PascalCase", "snake_case" },
  python = { "snake_case", "SCREAM_CASE", "camelCase" },
  rust = { "snake_case", "SCREAM_CASE", "camelCase" },
  go = { "camelCase", "PascalCase", "snake_case" },
  default = { "flatcase", "camelCase", "PascalCase", "snake_case", "SCREAM_CASE", "kebab-case", "COBOL-CASE" },
}

function M.set_preferences(tbl)
  if type(tbl) ~= "table" then
    return
  end
  for lang, order in pairs(tbl) do
    if type(order) == "table" then
      preferred[lang] = order
    end
  end
end

-- 🧠 Word splitter: acronyms, camel/Pascal/kebab/snake, digit transitions
function M.split_words(word)
  local parts = {}

  if word:find "_" then
    for w in word:gmatch "[^_]+" do
      table.insert(parts, w:lower())
    end
    return parts
  end

  if word:find "-" then
    for w in word:gmatch "[^%-]+" do
      table.insert(parts, w:lower())
    end
    return parts
  end

  if word:match "^[A-Z0-9]+$" then
    table.insert(parts, word:lower())
    return parts
  end

  local mixed = word:match "[a-z]" and word:match "[A-Z]"
  local digit_mix = word:match "[a-zA-Z]%d" or word:match "%d[a-zA-Z]"

  if mixed or digit_mix then
    local chunk = ""
    local function flush()
      if #chunk > 0 then
        table.insert(parts, chunk:lower())
        chunk = ""
      end
    end

    local n = #word
    for i = 1, n do
      local c = word:sub(i, i)
      local prev = i > 1 and word:sub(i - 1, i - 1) or ""
      local nextc = i < n and word:sub(i + 1, i + 1) or ""
      local c_digit = c:match "%d" ~= nil
      local prev_digit = prev ~= "" and prev:match "%d" ~= nil

      if (c_digit and prev ~= "" and not prev_digit) or (not c_digit and prev_digit) then
        -- digit <-> letter transition
        flush()
        chunk = c
      elseif c:match "%u" then
        if nextc ~= "" and nextc:match "%l" then
          flush()
          chunk = c
        elseif prev ~= "" and prev:match "%l" then
          flush()
          chunk = c
        else
          chunk = chunk .. c
        end
      else
        chunk = chunk .. c
      end
    end
    flush()
    return parts
  end

  table.insert(parts, word:lower())
  return parts
end

-- 🧩 Convert back into all case formats
function M.to_cases(parts)
  if #parts == 0 then
    return {}
  end

  local function upper_all(tbl)
    local res = {}
    for _, w in ipairs(tbl) do
      table.insert(res, w:upper())
    end
    return res
  end

  local first = parts[1] or ""
  local rest = {}
  for i = 2, #parts do
    rest[i - 1] = parts[i]:sub(1, 1):upper() .. parts[i]:sub(2)
  end

  local pascal = {}
  for _, w in ipairs(parts) do
    table.insert(pascal, w:sub(1, 1):upper() .. w:sub(2))
  end

  return {
    flatcase = table.concat(parts),
    camelCase = first .. table.concat(rest),
    PascalCase = table.concat(pascal),
    snake_case = table.concat(parts, "_"),
    SCREAM_CASE = table.concat(upper_all(parts), "_"),
    ["kebab-case"] = table.concat(parts, "-"),
    ["COBOL-CASE"] = table.concat(upper_all(parts), "-"),
  }
end

-- 🕵️ Detect case style (digit-aware)
function M.detect_style(word)
  local w = word
  if w:match "^[%l%d]+%-[%l%d%-]*$" then
    return "kebab-case"
  end
  if w:match "^[%u%d]+%-[%u%d%-]*$" then
    return "COBOL-CASE"
  end
  if w:match "^[%l%d]+_[%l%d_]*$" then
    return "snake_case"
  end
  if w:match "^[%u%d]+_[%u%d_]*$" then
    return "SCREAM_CASE"
  end
  if w:match "^[%l%d]+$" then
    return "flatcase"
  end
  if w:match "^[%u%d]+$" then
    return "SCREAM_CASE"
  end
  if w:match "^%u[%w]*$" then
    return "PascalCase"
  end
  if w:match "^%l[%w]*%u[%w]*$" then
    return "camelCase"
  end
  return "flatcase"
end

-- 🔁 Cycle case style (steps-aware)
function M.cycle_case(word, lang, reverse, steps)
  steps = steps or 1
  if steps < 1 then
    steps = 1
  end
  local direction = reverse and -1 or 1
  local current = word

  for _ = 1, steps do
    local parts = M.split_words(current)
    local all = M.to_cases(parts)
    local style = M.detect_style(current)
    local order = preferred[lang or ""] or preferred.default
    local idx = vim.tbl_indexof(order, style) or 1
    local len = #order
    local advanced = false

    for _ = 1, len do
      idx = ((idx - 1) + direction) % len + 1
      local next_style = order[idx]
      local candidate = all[next_style]
      if candidate and candidate ~= current then
        current = candidate
        advanced = true
        break
      end
    end

    if not advanced then
      break
    end
  end

  return current
end

return M

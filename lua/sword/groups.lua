-- lua/sword/groups.lua
local M = {}

local default_groups = {
  { "true", "false" },
  { "yes", "no" },
  { "on", "off" },
  { "enable", "disable" },
  { "up", "down" },
  { "left", "right" },
  { "begin", "end" },
  { "first", "last" },
  { "min", "max" },
  { "width", "height" },
  { "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday" },
  { "public", "private", "protected" },
  -- Symbols / Operators
  { "==", "!=", "~=" },
  { "===", "!==" },
  { "<=", ">=" },
  { "<", ">" },
  { "<-", "->" },
  { "&&", "||" },
  { "+=", "-=" },
  { "*=", "/=" },
  -- Checkboxes
  { "[]", "[ ]", "[x]", "[X]" },
  { "- [ ]", "- [x]" },
}

-- Internal normalized representation: { label = string|nil, items = { ... } }
local groups = {}

local function normalize(g)
  if type(g) ~= "table" then
    return nil
  end
  if g.items then
    return { label = g.label, items = g.items }
  end
  return { items = g }
end

function M.defaults()
  return vim.deepcopy(default_groups)
end

function M.set(list)
  groups = {}
  for _, g in ipairs(list or {}) do
    local n = normalize(g)
    if n then
      table.insert(groups, n)
    end
  end
end

function M.add(group)
  local n = normalize(group)
  if n then
    table.insert(groups, n)
  end
end

-- Returns the live internal table (no lazy seeding; setup() is responsible).
function M.get()
  return groups
end

function M.list()
  return vim.deepcopy(groups)
end

function M.remove(idx_or_name)
  if type(idx_or_name) == "number" then
    return table.remove(groups, idx_or_name) ~= nil
  end
  for i, g in ipairs(groups) do
    if g.label == idx_or_name then
      table.remove(groups, i)
      return true
    end
  end
  return false
end

-- -> group, item_index, group_index
function M.find(token)
  for gi, g in ipairs(groups) do
    for ii, t in ipairs(g.items) do
      if t == token then
        return g, ii, gi
      end
    end
  end
end

return M

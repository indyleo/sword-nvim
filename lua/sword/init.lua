-- lua/sword/init.lua
local M = {}

M.groups = require "sword.groups"
M.signs = require "sword.signs"
M.core = require "sword.core"
M.commands = require "sword.commands"
local case = require "sword.case"

M.config = {
  popup_timeout = 1000,
  mappings = true,
  dot_repeat = true,
  default_groups = true,
  custom_groups = {},
  lang_preferences = {},
  filetype_mappings = nil,
  auto_load_groups = false,
}

local function groups_path()
  return vim.fn.stdpath "data" .. "/sword/groups.json"
end

function M.load_saved_groups()
  local path = groups_path()
  if vim.fn.filereadable(path) == 0 then
    return nil
  end
  local ok, content = pcall(vim.fn.readfile, path)
  if not ok or not content then
    return nil
  end
  local ok2, data = pcall(vim.json.decode, table.concat(content, "\n"))
  if not ok2 or type(data) ~= "table" then
    return nil
  end
  return data
end

function M.save_groups()
  local path = groups_path()
  vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
  local data = vim.json.encode(M.groups.list())
  local ok = pcall(vim.fn.writefile, { data }, path)
  if not ok then
    vim.notify("Sword: failed to save groups to " .. path, vim.log.levels.ERROR)
    return false
  end
  vim.notify("Sword: saved groups to " .. path, vim.log.levels.INFO)
  return true
end

function M.load_groups_command()
  local saved = M.load_saved_groups()
  if not saved then
    vim.notify("Sword: no saved groups found", vim.log.levels.WARN)
    return
  end
  M.apply_custom_groups(saved)
  vim.notify("Sword: groups loaded", vim.log.levels.INFO)
end

-- Rebuild the group list from defaults + provided custom list.
function M.apply_custom_groups(custom)
  M.config.custom_groups = custom or {}
  local list = {}
  if M.config.default_groups then
    for _, g in ipairs(M.groups.defaults()) do
      table.insert(list, vim.deepcopy(g))
    end
  end
  for _, g in ipairs(M.config.custom_groups) do
    table.insert(list, g)
  end
  M.groups.set(list)
  M.core.refresh_symbols()
end

local function build_group_list(config)
  local list = {}
  if config.default_groups then
    for _, g in ipairs(M.groups.defaults()) do
      table.insert(list, vim.deepcopy(g))
    end
  end

  local custom = config.custom_groups or {}
  if config.auto_load_groups then
    local saved = M.load_saved_groups()
    if saved then
      custom = saved
    end
  end

  for _, g in ipairs(custom) do
    table.insert(list, g)
  end
  return list
end

function M.setup_mappings()
  local map = vim.keymap.set
  local function count()
    return vim.v.count > 0 and vim.v.count or 1
  end

  map("n", "<leader>sw", function()
    M.core.replace(false, count())
  end, { desc = "Sword: Swap Next" })
  map("n", "<leader>sW", function()
    M.core.replace(true, count())
  end, { desc = "Sword: Swap Prev" })
  map("n", "<leader>ss", function()
    M.core.change_sign()
  end, { desc = "Sword: Swap Sign (+/-)" })
  map("n", "<leader>sc", function()
    M.core.case_cycle(false, false, count())
  end, { desc = "Sword: Case Cycle" })
  map("n", "<leader>sC", function()
    M.core.case_cycle(true, false, count())
  end, { desc = "Sword: Case Cycle Back" })

  -- Visual: route through range-aware commands (they pass is_visual = true)
  map("x", "<leader>sc", ":SwapCNext<CR>", { desc = "Sword: Case Cycle (visual)" })
  map("x", "<leader>sC", ":SwapCPrev<CR>", { desc = "Sword: Case Cycle Back (visual)" })

  -- Operator targets (usable via g@ / custom mappings)
  map("n", "<Plug>(sword-swap)", function()
    vim.o.operatorfunc = "v:lua.require'sword'._operator_swap"
    return "g@"
  end, { expr = true, desc = "Sword: swap operator" })
  map("n", "<Plug>(sword-case)", function()
    vim.o.operatorfunc = "v:lua.require'sword'._operator_case"
    return "g@"
  end, { expr = true, desc = "Sword: case operator" })

  if M.config.dot_repeat then
    map("n", ".", function()
      if M.core.should_repeat() then
        M.core.repeat_last()
      else
        -- Native dot-repeat, no remap
        vim.api.nvim_feedkeys(".", "n", false)
      end
    end, { desc = "Sword: Repeat" })
  end
end

function M.setup_filetype_mappings()
  local ftmap = M.config.filetype_mappings or {}
  local aug = vim.api.nvim_create_augroup("SwordFiletypeMappings", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = aug,
    callback = function()
      local ft = vim.bo.filetype
      local cfg = ftmap[ft]
      if not cfg then
        return
      end
      local buf = vim.api.nvim_get_current_buf()
      local function c()
        return vim.v.count > 0 and vim.v.count or 1
      end
      local function set(key, fn, desc)
        if key then
          vim.keymap.set("n", key, fn, { buffer = buf, desc = desc })
        end
      end
      set(cfg.next, function()
        M.core.replace(false, c())
      end, "Sword: Swap Next")
      set(cfg.prev, function()
        M.core.replace(true, c())
      end, "Sword: Swap Prev")
      set(cfg.sign, function()
        M.core.change_sign()
      end, "Sword: Swap Sign")
      set(cfg.case, function()
        M.core.case_cycle(false, false, c())
      end, "Sword: Case Cycle")
      set(cfg.case_prev, function()
        M.core.case_cycle(true, false, c())
      end, "Sword: Case Cycle Back")
    end,
  })
end

function M.setup_which_key()
  local ok, wk = pcall(require, "which-key")
  if not ok or not wk then
    return
  end

  if wk.add then
    pcall(wk.add, {
      { "<leader>s", group = "sword" },
      { "<leader>sw", desc = "Sword: Swap Next" },
      { "<leader>sW", desc = "Sword: Swap Prev" },
      { "<leader>ss", desc = "Sword: Swap Sign" },
      { "<leader>sc", desc = "Sword: Case Cycle" },
      { "<leader>sC", desc = "Sword: Case Cycle Back" },
    })
  elseif wk.register then
    pcall(wk.register, {
      ["<leader>s"] = { group = "sword" },
      ["<leader>sw"] = { desc = "Sword: Swap Next" },
      ["<leader>sW"] = { desc = "Sword: Swap Prev" },
      ["<leader>ss"] = { desc = "Sword: Swap Sign" },
      ["<leader>sc"] = { desc = "Sword: Case Cycle" },
      ["<leader>sC"] = { desc = "Sword: Case Cycle Back" },
    }, { mode = "n" })
  end
end

-- Operator stubs (called after g@ + motion)
function M._operator_swap()
  M.core.replace(false, vim.v.count > 0 and vim.v.count or 1)
end

function M._operator_case()
  M.core.case_cycle(false, false, vim.v.count > 0 and vim.v.count or 1)
end

function M.pick()
  local items = {}
  for _, group in ipairs(M.groups.get()) do
    local prefix = group.label and (group.label .. ": ") or ""
    for _, token in ipairs(group.items) do
      table.insert(items, { label = prefix .. token, token = token })
    end
  end
  if #items == 0 then
    vim.notify("Sword: no groups available", vim.log.levels.WARN)
    return
  end
  vim.ui.select(items, {
    prompt = "Sword: pick replacement",
    format_item = function(it)
      return it.label
    end,
  }, function(choice)
    if not choice then
      return
    end
    M.core.replace_picked(choice.token)
  end)
end

function M.show_log()
  local log = M.core.get_log()
  if #log == 0 then
    vim.notify("Sword: log is empty", vim.log.levels.INFO)
    return
  end
  local items = {}
  for i, e in ipairs(log) do
    table.insert(items, {
      label = string.format("%2d. %-4s %s → %s  (row %d)", i, e.op, e.before, e.after, e.row),
      entry = e,
    })
  end
  vim.ui.select(items, {
    prompt = "Sword: recent operations",
    format_item = function(it)
      return it.label
    end,
  }, function(choice)
    if not choice then
      return
    end
    local row = math.max(1, math.min(choice.entry.row, vim.api.nvim_buf_line_count(0)))
    pcall(vim.api.nvim_win_set_cursor, 0, { row, choice.entry.col })
  end)
end

function M.setup(opts)
  M.config = vim.tbl_extend("force", {
    popup_timeout = 1000,
    mappings = true,
    dot_repeat = true,
    default_groups = true,
    custom_groups = {},
    lang_preferences = {},
    filetype_mappings = nil,
    auto_load_groups = false,
  }, opts or {})

  -- Wire popup timeout
  M.core.popup_timeout = M.config.popup_timeout

  -- Wire language case preferences
  case.set_preferences(M.config.lang_preferences)

  -- Build groups from scratch (no duplication on reload)
  local list = build_group_list(M.config)
  M.groups.set(list)
  M.core.refresh_symbols()

  -- Single source of truth for commands
  M.commands.setup_commands()

  if M.config.mappings then
    M.setup_mappings()
  end

  if M.config.filetype_mappings then
    M.setup_filetype_mappings()
  end

  M.setup_which_key()
end

return M

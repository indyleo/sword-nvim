-- lua/sword/commands.lua
local sword = require "sword.core"
local tests = require "sword.test"

local function mkcmd(name, fn, opts)
  pcall(vim.api.nvim_del_user_command, name)
  vim.api.nvim_create_user_command(name, fn, opts or {})
end

local function setup_commands()
  mkcmd("SwapNext", function(opts)
    sword.replace(false, opts.count > 0 and opts.count or 1)
  end, { count = true, desc = "Cycle replacement forward" })

  mkcmd("SwapPrev", function(opts)
    sword.replace(true, opts.count > 0 and opts.count or 1)
  end, { count = true, desc = "Cycle replacement backward" })

  mkcmd("SwapSign", function()
    sword.change_sign()
  end, { desc = "Toggle sign / incrementor" })

  mkcmd("SwapCNext", function(opts)
    sword.case_cycle(false, opts.range > 0, 1)
  end, { range = true, desc = "Cycle case replacement forward" })

  mkcmd("SwapCPrev", function(opts)
    sword.case_cycle(true, opts.range > 0, 1)
  end, { range = true, desc = "Cycle case replacement backward" })

  -- Test commands
  mkcmd("SwapTest", function()
    tests.all()
  end, { desc = "Run all Sword tests" })

  mkcmd("SwapTestCase", function()
    tests.case_test()
  end, { desc = "Run case cycling tests" })

  mkcmd("SwapTestSwap", function()
    tests.swap_test()
  end, { desc = "Run swap/replacement tests" })

  mkcmd("SwapBenchmark", function(opts)
    local iterations = tonumber(opts.args) or 10000
    tests.benchmark(iterations)
  end, { nargs = "?", desc = "Run performance benchmark (optional: iterations)" })

  -- UX / persistence / log
  mkcmd("SwapPick", function()
    require("sword").pick()
  end, { desc = "Pick a replacement from all groups" })

  mkcmd("SwapSaveGroups", function()
    require("sword").save_groups()
  end, { desc = "Save current groups to disk" })

  mkcmd("SwapLoadGroups", function()
    require("sword").load_groups_command()
  end, { desc = "Load groups from disk" })

  mkcmd("SwapLog", function()
    require("sword").show_log()
  end, { desc = "Show recent sword operations" })
end

return { setup_commands = setup_commands }

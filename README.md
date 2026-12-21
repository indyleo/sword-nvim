# sword.nvim

A powerful word swapping and case cycling plugin for Neovim. Quickly toggle
between related words (`true`/`false`, `on`/`off`) and cycle through case styles
(`camelCase`, `snake_case`, `PascalCase`, …) with intuitive keybindings.

## ✨ What's new

- **Count support** — `3<leader>sw` advances three positions; `3<leader>sc` skips three case styles.
- **Fixed sign toggling** — decimals (`-3.14`), hex (`0xFF`/`0XFF`), binary (`0b1010`), octal (`0o77`), and `++`/`--` now target the occurrence under the cursor.
- **Multi-line visual case cycling** — selection is handled row-by-row and restored with `gv`.
- **`popup_timeout`, `default_groups`, `lang_preferences`** are now honored.
- **No duplicate groups** on reload — `setup()` rebuilds the group list from scratch.
- **Native `.` preserved** — dot-repeat falls back to Neovim's built-in when no sword op was just applied.
- **New commands** — `:SwapSign`, `:SwapCPrev`, `:SwapPick`, `:SwapSaveGroups`, `:SwapLoadGroups`, `:SwapLog`.
- **Group metadata** — groups can be `{ label = "Boolean", items = { "true", "false" } }`.
- **Group API** — `require("sword.groups").set/add/remove/list/find`.
- **Safe popups** — fall back to `vim.notify`; no crash in headless/tiny windows.
- **Filetype-scoped mappings** and **which-key** integration.

## 📦 Installation

### vim.pack (Neovim 0.10+)

```lua
-- init.lua
vim.pack.add {
  { src = "https://github.com/indyleo/sword-nvim" },
}
require("sword").setup()
```

If you pin to a specific ref, use `{ src = ..., version = "…" }`.

### lazy.nvim

```lua
return {
  "indyleo/sword-nvim",
  lazy = false,
  config = function()
    require("sword").setup {
      popup_timeout = 1000,
      mappings = true,
      custom_groups = {
        { "foo", "bar", "baz" },
        { label = "Boolean", items = { "true", "false" } },
      },
    }
  end,
}
```

### pckr.nvim

```lua
require("pckr").add {
  {
    "indyleo/sword-nvim",
    config = function()
      require("sword").setup()
    end,
  },
}
```

## ⌨️ Default Keymappings

| Mode   | Key          | Action                           |
| ------ | ------------ | -------------------------------- |
| Normal | `<leader>sw` | Cycle word forward (swap group)  |
| Normal | `<leader>sW` | Cycle word backward (swap group) |
| Normal | `<leader>ss` | Toggle sign / incrementor        |
| Normal | `<leader>sc` | Cycle case forward               |
| Normal | `<leader>sC` | Cycle case backward              |
| Visual | `<leader>sc` | Cycle case on selection          |
| Visual | `<leader>sC` | Cycle case on selection (back)   |
| Normal | `.`          | Repeat last sword operation      |

Counts are honored in Normal mode: `3<leader>sw` advances three positions in the
group, and `3<leader>sc` skips three case styles.

> **Note:** The `.` mapping is gated behind a change-tick check. If no sword
> operation has been performed since the last normal edit, `.` falls back to
> Neovim's built-in dot-repeat.

Disable default mappings with `mappings = false`, or turn off the `.` override
with `dot_repeat = false`:

```lua
require("sword").setup { mappings = false }

vim.keymap.set("n", "<leader>cw", "<cmd>SwapNext<CR>", { desc = "Sword: next" })
vim.keymap.set("n", "<leader>cW", "<cmd>SwapPrev<CR>", { desc = "Sword: prev" })
vim.keymap.set("n", "<leader>cc", "<cmd>SwapCNext<CR>", { desc = "Sword: case" })
vim.keymap.set("n", "<leader>cs", "<cmd>SwapSign<CR>", { desc = "Sword: sign" })
```

## 🎯 Usage Examples

### Word swapping

Place the cursor on a word and press `<leader>sw`:

```text
true    →  false   →  true
on      →  off     →  on
yes     →  no      →  maybe  →  yes
monday  →  tuesday →  wednesday  →  ...
++      →  --      →  ++
-42     →  42      →  -42
```

### Case cycling

```text
myVariable   →  MyVariable   →  my_variable  →  MY_VARIABLE  →  ...
HTTPRequest  →  httpRequest  →  HttpRequest  →  http_request  →  ...
user_id      →  userId       →  UserId       →  USER_ID      →  ...
```

### Visual mode

Select text and press `<leader>sc`:

```text
"some_variable_name"  →  "someVariableName"  →  "SomeVariableName"
```

Multi-line selections are handled row-by-row, and the selection is restored
after cycling so you can cycle again with another press.

### Sign toggling

```text
-42     →  42      →  -42
0xFF    →  -0xFF   →  0xFF
0XFF    →  -0XFF   →  0XFF
0b1010  →  -0b1010 →  0b1010
0o77    →  -0o77   →  0o77
i++     →  i--     →  i++
```

Sign toggling rules:

- Floats are kept intact; the cursor can be anywhere inside the literal
  (`-3.14` with cursor on `.`, `1`, or `4` all toggle the whole number).
- `0` stays `0`, and `-0` normalizes to `0` (zero is never signed).
- Suffixed literals keep their suffix on the numeric part (`42L ↔ -42L`,
  `3.14f ↔ -3.14f`).
- `++`/`--` toggle targets the occurrence under the cursor — in `i++ j++`
  with cursor on the second `++`, only the second becomes `--`.
- Numbers embedded in identifiers (`foo2bar`) are not toggled.

### Repeat

1. Cursor on `"true"`, press `<leader>sw` → `"false"`
2. Move to another `"true"`
3. Press `.` → `"false"`

Because the `.` mapping checks the buffer's change tick, a normal edit like `x`
or `dd` in between will cause `.` to repeat _that_ edit instead — standard
dot-repeat is preserved.

## 🎮 Commands

| Command                       | Description                             |
| ----------------------------- | --------------------------------------- |
| `:SwapNext [count]`           | Cycle word forward through swap group   |
| `:SwapPrev [count]`           | Cycle word backward through swap group  |
| `:SwapSign`                   | Toggle sign / `++` / `--`               |
| `:SwapCNext`                  | Cycle case style forward (range-aware)  |
| `:SwapCPrev`                  | Cycle case style backward (range-aware) |
| `:SwapPick`                   | Pick a replacement from all groups      |
| `:SwapSaveGroups`             | Save current groups to disk             |
| `:SwapLoadGroups`             | Load groups from disk                   |
| `:SwapLog`                    | Show recent operations                  |
| `:SwapTest`                   | Run all tests                           |
| `:SwapTestCase`               | Run case cycling tests                  |
| `:SwapTestSwap`               | Run swap/replacement tests              |
| `:SwapBenchmark [iterations]` | Run performance benchmark               |

## ⚙️ Configuration

### Full example

```lua
require("sword").setup {
  -- Popup display duration (ms). Applies to all sword popups.
  popup_timeout = 1000,

  -- Enable/disable default keymappings.
  mappings = true,

  -- Gate the `.` override behind a change-tick check so native dot-repeat
  -- still works when no sword op was just performed.
  dot_repeat = true,

  -- Seed swap groups with the built-in defaults.
  -- Set to false to start with an empty list (custom_groups only).
  default_groups = true,

  -- Add custom swap groups. Groups are appended to the built-in list
  -- (or used alone when default_groups = false).
  -- Each entry may be a plain array or { label = ..., items = { ... } }.
  custom_groups = {
    { "foo", "bar", "baz" },
    { label = "Boolean", items = { "true", "false" } },
    { "public", "private", "protected" },
    { "get", "post", "put", "delete", "patch" },
    { "development", "staging", "production" },
  },

  -- Preferred case order per filetype. Falls back to the built-in list
  -- for that filetype, or to the generic order.
  lang_preferences = {
    lua        = { "snake_case", "camelCase", "PascalCase" },
    python     = { "snake_case", "SCREAM_CASE" },
    javascript = { "camelCase", "PascalCase" },
  },

  -- Buffer-local mappings registered on FileType.
  filetype_mappings = {
    lua        = { next = "<leader>sw", case = "<leader>sc", sign = "<leader>ss" },
    javascript = { next = "<leader>sw", case = "<leader>sc" },
  },

  -- Load stdpath("data")/sword/groups.json on setup() if present.
  auto_load_groups = false,
}
```

### Configuration reference

| Option              | Type      | Default | Description                                                      |
| ------------------- | --------- | ------- | ---------------------------------------------------------------- |
| `popup_timeout`     | `number`  | `1000`  | Popup duration in ms. Falls back to `vim.notify` if popup fails. |
| `mappings`          | `boolean` | `true`  | Register default keymappings.                                    |
| `dot_repeat`        | `boolean` | `true`  | Gate the `.` override behind a change-tick check.                |
| `default_groups`    | `boolean` | `true`  | Seed built-in swap groups. Set `false` to start empty.           |
| `custom_groups`     | `table[]` | `{}`    | Extra groups (arrays or `{ label, items }`).                     |
| `lang_preferences`  | `table`   | `{}`    | Per-filetype case cycle order.                                   |
| `filetype_mappings` | `table`   | `nil`   | Buffer-local mappings per filetype.                              |
| `auto_load_groups`  | `boolean` | `false` | Load saved groups from disk on `setup()`.                        |

### Built-in swap groups

```lua
{ "true", "false" }
{ "yes", "no" }
{ "on", "off" }
{ "enable", "disable" }
{ "up", "down" }
{ "left", "right" }
{ "begin", "end" }
{ "first", "last" }
{ "min", "max" }
{ "width", "height" }
{ "monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday" }
{ "public", "private", "protected" }
{ "==", "!=", "~=" }
{ "===", "!==" }
{ "<=", ">=" }
{ "<", ">" }
{ "<-", "->" }
{ "&&", "||" }
{ "+=", "-=" }
{ "*=", "/=" }
{ "[]", "[ ]", "[x]", "[X]" }
{ "- [ ]", "- [x]" }
```

### Group metadata

Groups may be plain arrays or carry a label used in popups:

```lua
custom_groups = {
  { "yes", "no" },                                    -- "Swap → no"
  { label = "Boolean", items = { "true", "false" } }, -- "Boolean → false"
}
```

The popup reads `Boolean → false` when a label exists, otherwise
`Swap → false`.

### Group management API

```lua
local groups = require("sword.groups")

groups.set(list)          -- replace all groups
groups.add(group)         -- append one group
groups.remove(idx_or_name) -- remove by index or label; returns boolean
groups.list()             -- deep copy of the current list
groups.get()              -- live internal list (use with care)
groups.find(token)        -- -> group, item_index, group_index (or nil)
groups.defaults()         -- deep copy of the built-in defaults
```

`setup()` always calls `groups.set()` with a freshly built list, so repeated
`setup()` calls (lazy reload, `:PackerCompile`, `:source $MYVIMRC`) never
duplicate groups.

### Persistent groups

Save and restore the full group list as JSON:

```vim
:SwapSaveGroups     " writes stdpath("data")/sword/groups.json
:SwapLoadGroups     " reads it back and replaces the current list
```

Set `auto_load_groups = true` to load the saved file automatically during
`setup()`. The file format is a JSON array whose entries are either
`{ "a", "b", ... }` or `{ "label": "...", "items": { ... } }`.

### `:SwapPick`

Open a `vim.ui.select` picker over every `(label, token)` pair from every
group. Selecting a token replaces the word under the cursor (through
`casing.match_case`) and records the operation so `.` can repeat it. Works with
any `vim.ui.select` provider (`telescope-ui-select`, `fzf-lua`, `snacks`,
the built-in fallback, …).

### `:SwapLog`

Keeps a ring buffer of the last 20 operations
(`{ row, col, before, after, op }`). `:SwapLog` opens a `vim.ui.select` over
them; selecting an entry jumps to its row/column.

## 🎨 Supported case styles

| Style       | Example       |
| ----------- | ------------- |
| flatcase    | `myvariable`  |
| camelCase   | `myVariable`  |
| PascalCase  | `MyVariable`  |
| snake_case  | `my_variable` |
| SCREAM_CASE | `MY_VARIABLE` |
| kebab-case  | `my-variable` |
| COBOL-CASE  | `MY-VARIABLE` |

The plugin handles acronyms (`HTTPRequest` → `["http","request"]`), mixed case
(`XMLParser` → `["xml","parser"]`), and numbers (`file_v2` → `["file","v2"]`,
`ABC123def` → `["abc","123","def"]`). `detect_style` is digit-aware:
`my2Var` → `camelCase`, `MY2_VAR` → `SCREAM_CASE`, `HTTP` → `SCREAM_CASE`.

When the cursor is on a kebab identifier (`my-variable`) and you press
`<leader>sc`, the whole identifier cycles as a unit — not just the fragment
under the cursor.

## 🧪 Running tests

```vim
:SwapTest
:SwapTestCase
:SwapTestSwap
:SwapBenchmark        " default 10k iterations
:SwapBenchmark 50000
```

Or from Lua:

```lua
require("sword.test").all()
require("sword.test").assertions()  -- unit + integration assertions
require("sword.test").benchmark(10000)
```

Headless smoke test:

```sh
nvim --headless -u NONE -c "set rtp+=." \
  -c "lua require('sword.test').assertions()" -c "qa!"
```

`assertions()` covers `case.detect_style`, `case.split_words`,
`signs.toggle_sign`, `core.change_sign` (float and `++`/`--` integration), and
multi-line visual `core.case_cycle`.

## 🐛 Troubleshooting

### Mappings not working

```lua
require("sword").setup { mappings = true }
```

### Dot-repeat doesn't repeat the last edit

If you enabled `dot_repeat = true` (the default), `.` only repeats a sword
operation while the buffer hasn't changed since that operation. Any normal edit
(`x`, `dd`, insert typing, …) restores native dot-repeat behaviour. If you want
Neovim's `.` completely untouched, set `dot_repeat = false`.

### Swap groups not being used

Verify you passed them to `setup()` — groups are not read lazily from disk
unless `auto_load_groups = true`:

```lua
require("sword").setup {
  default_groups = true,
  custom_groups = { { "your", "custom", "groups" } },
}
```

If you previously saved groups with `:SwapSaveGroups`, `auto_load_groups = true`
will load _that file_ instead of the `custom_groups` table in your config.

### Case cycling stuck on `flatcase`

Detection falls back to `flatcase` when it can't recognise a style. Override per
filetype:

```lua
require("sword").setup {
  lang_preferences = {
    myft = { "snake_case", "camelCase", "PascalCase" },
  },
}
```

### Popups not appearing

Popups are suppressed if `nvim_open_win` fails (headless, tiny windows, cmdline
races) and fall back to `vim.notify`. To test headless:

```sh
nvim --headless -u NONE -c "set rtp+=." \
  -c "lua require('sword').setup{}" -c "qa!"
```

## 🤝 Contributing

Bug reports, feature requests, PRs, and additional swap groups are welcome.

## 📄 License

MIT — see `LICENSE`.

## 🙏 Credits

Created by [@indyleo](https://github.com/indyleo).

---

**Enjoy swapping! 🗡️**

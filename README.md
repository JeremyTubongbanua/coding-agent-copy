# coding-agent-copy

Neovim plugin: copy a `path:start-end` reference to the clipboard for pasting into a coding agent (Claude Code, etc).

```
lua/coding-agent-copy/init.lua:33-41
```

## Install (lazy.nvim)

```lua
return {
  "JeremyTubongbanua/coding-agent-copy",
  cmd = "CodingAgentCopy",
  keys = {
    { "<leader>y", function() require("coding-agent-copy").yank_range_ref() end, mode = "x", desc = "Yank code ref (path:lines)" },
  },
  opts = {},
}
```

`opts = {}` makes lazy.nvim call `setup()`. Omit it and the defaults apply — `:CodingAgentCopy` is registered either way.

## Command

`:CodingAgentCopy` copies a ref for the current line, or for the range it is given:

```vim
:CodingAgentCopy               " current line     -> lua/init.lua:12
:'<,'>CodingAgentCopy          " visual selection -> lua/init.lua:12-20
:10,20CodingAgentCopy          " explicit range   -> lua/init.lua:10-20
```

Pressing `:` in visual mode inserts `'<,'>` for you, so `:CodingAgentCopy<CR>` from a selection just works.

Any config key can be overridden for a single invocation as `key=value` (tab-completes):

```vim
:'<,'>CodingAgentCopy path_style=absolute
:'<,'>CodingAgentCopy prefix=@ path_style=git
:CodingAgentCopy notify=false
```

Overridable from the command line: `path_style`, `base_dir`, `prefix`, `suffix`, `notify`.

## Configuration

Defaults:

```lua
require("coding-agent-copy").setup({
  path_style = "relative",
  base_dir = nil,
  prefix = "",
  suffix = "",
  registers = { "+", '"' },
  notify = true,
  command = "CodingAgentCopy",
})
```

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `path_style` | string | `"relative"` | How the path is rendered. See table below. |
| `base_dir` | string \| fun(abs): string \| nil | `nil` | Emit the path relative to this directory. Overrides `path_style`. Passed through `expand()`, so `~` works. |
| `prefix` | string | `""` | Prepended to the ref. Use `"@"` for `@lua/init.lua:3-7`. |
| `suffix` | string | `""` | Appended to the ref. |
| `registers` | string[] | `{ "+", '"' }` | Registers to write to. `"+"` is the system clipboard, `'"'` is the unnamed register. |
| `notify` | boolean | `true` | Show the copied ref with `vim.notify`. |
| `command` | string \| false | `"CodingAgentCopy"` | Name of the user command. `false` skips creating it. |

### `path_style`

For a buffer at `/home/me/proj/lua/init.lua`, with nvim's cwd at `/home/me/proj`:

| Value | Output |
| --- | --- |
| `"relative"` | `lua/init.lua:3-7` — relative to nvim's cwd |
| `"absolute"` | `/home/me/proj/lua/init.lua:3-7` |
| `"git"` | `lua/init.lua:3-7` — relative to the nearest `.git` root, wherever the cwd is |
| `"home"` | `~/proj/lua/init.lua:3-7` |
| `"filename"` | `init.lua:3-7` |

`"git"` falls back to `"relative"` (with a warning) when no `.git` root is found.

### Examples

Absolute paths prefixed with `@`:

```lua
require("coding-agent-copy").setup({
  path_style = "absolute",
  prefix = "@",
})
-- @/home/me/proj/lua/init.lua:3-7
```

Always relative to a fixed monorepo root:

```lua
require("coding-agent-copy").setup({
  base_dir = "~/GitHub/personal/monorepo",
})
-- packages/app/lua/init.lua:3-7
```

Compute the base directory per buffer:

```lua
require("coding-agent-copy").setup({
  base_dir = function(abs)
    return abs:match("^(.*/packages/[^/]+)/") or vim.fn.getcwd()
  end,
})
```

Clipboard only, no in-editor register, no notification:

```lua
require("coding-agent-copy").setup({
  registers = { "+" },
  notify = false,
})
```

## Keymaps

`yank_range_ref()` takes the same options as `setup()`, so one keymap can differ from your defaults:

```lua
vim.keymap.set("x", "<leader>y", function()
  require("coding-agent-copy").yank_range_ref()
end, { desc = "Yank code ref" })

vim.keymap.set("x", "<leader>Y", function()
  require("coding-agent-copy").yank_range_ref({ path_style = "absolute", prefix = "@" })
end, { desc = "Yank absolute code ref" })
```

## API

| Function | Description |
| --- | --- |
| `setup(opts)` | Apply config and create the user command. |
| `yank_range_ref(overrides?)` | Build the ref, write it to the registers, notify. Returns the ref. |
| `ref(overrides?)` | Build and return the ref without copying. Returns `ref, start_line, end_line`. |

`overrides` also accepts `line1` and `line2` to force an explicit range:

```lua
local ref = require("coding-agent-copy").ref({ line1 = 10, line2 = 20, path_style = "git" })
```

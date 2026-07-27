# coding-agent-copy

Neovim plugin: in visual mode, copy a `path:start-end` reference (relative to
nvim's working directory) to the clipboard for pasting into a coding agent
(Claude Code, etc).

## Install (lazy.nvim)

```lua
return {
  "JeremyTubongbanua/coding-agent-copy",
  keys = {
    { "<leader>y", function() require("coding-agent-copy").yank_range_ref() end, mode = "x", desc = "Yank code ref (path:lines)" },
  },
}
```

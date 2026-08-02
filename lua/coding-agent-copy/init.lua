local M = {}

local TITLE = "coding-agent-copy"

local defaults = {
  -- How the path is rendered.
  --   "relative" -> relative to nvim's cwd            (lua/foo/init.lua)
  --   "absolute" -> full path                         (/home/me/proj/lua/foo/init.lua)
  --   "git"      -> relative to the nearest .git root (lua/foo/init.lua)
  --   "home"     -> absolute, with $HOME as ~         (~/proj/lua/foo/init.lua)
  --   "filename" -> basename only                     (init.lua)
  path_style = "relative",

  -- Override path_style with your own base directory. String, or a function
  -- receiving the buffer's absolute path and returning a directory.
  -- The path is emitted relative to this directory.
  base_dir = nil,

  -- Prepended to the ref. Set to "@" for "@lua/foo/init.lua:3-7".
  prefix = "",

  -- Appended to the ref.
  suffix = "",

  -- Sits between the path and the line numbers. Set to "" to drop it,
  -- or "#" for "lua/foo/init.lua#3-7".
  separator = ":",

  -- Registers the ref is written to. "+" is the system clipboard,
  -- '"' is the unnamed register (so you can paste inside nvim).
  registers = { "+", '"' },

  -- Show the copied ref via vim.notify.
  notify = true,

  -- Name of the user command created by setup(). Set to false to skip it.
  command = "CodingAgentCopy",
}

M.config = vim.deepcopy(defaults)

local function warn(msg)
  vim.notify(msg, vim.log.levels.WARN, { title = TITLE })
end

local function make_relative(abs, base)
  base = vim.fs.normalize(base)
  abs = vim.fs.normalize(abs)
  if base ~= "/" then
    base = base:gsub("/+$", "")
  end
  if abs == base then
    return abs
  end
  local prefix = base == "/" and "/" or base .. "/"
  if abs:sub(1, #prefix) == prefix then
    return abs:sub(#prefix + 1)
  end
  return abs
end

local function git_root(abs)
  local dotgit = vim.fs.find(".git", { path = vim.fs.dirname(abs), upward = true })[1]
  if not dotgit then
    return nil
  end
  return vim.fs.dirname(dotgit)
end

local function resolve_path(cfg)
  local abs = vim.fn.expand("%:p")
  if abs == "" then
    return nil
  end

  local base = cfg.base_dir
  if type(base) == "function" then
    base = base(abs)
  end
  if type(base) == "string" and base ~= "" then
    return make_relative(abs, vim.fn.expand(base))
  end

  local style = cfg.path_style
  if style == "absolute" then
    return vim.fs.normalize(abs)
  elseif style == "home" then
    return vim.fn.expand("%:~")
  elseif style == "filename" then
    return vim.fn.expand("%:t")
  elseif style == "git" then
    local root = git_root(abs)
    if root then
      return make_relative(abs, root)
    end
    warn("No .git root found; falling back to a cwd-relative path")
    return vim.fn.expand("%:.")
  elseif style == "relative" then
    return vim.fn.expand("%:.")
  end

  warn(("Unknown path_style %q; using \"relative\""):format(tostring(style)))
  return vim.fn.expand("%:.")
end

local function visual_range()
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    local a, b = vim.fn.line("v"), vim.fn.line(".")
    if a > b then
      a, b = b, a
    end
    return a, b
  end
  -- Not in visual mode: fall back to the last visual selection if the marks
  -- are in this buffer, otherwise the cursor line.
  local a, b = vim.fn.line("'<"), vim.fn.line("'>")
  if a > 0 and b > 0 then
    if a > b then
      a, b = b, a
    end
    return a, b
  end
  local line = vim.fn.line(".")
  return line, line
end

--- Build the ref string without copying it.
--- @param overrides table|nil per-call config overrides
--- @return string|nil ref, integer|nil start_line, integer|nil end_line
function M.ref(overrides)
  local cfg = vim.tbl_deep_extend("force", M.config, overrides or {})
  local path = resolve_path(cfg)
  if not path then
    return nil
  end

  local a, b = cfg.line1, cfg.line2
  if not (a and b) then
    a, b = visual_range()
  end
  if a > b then
    a, b = b, a
  end

  local sep = cfg.separator or ""
  local body = a == b and ("%s%s%d"):format(path, sep, a)
    or ("%s%s%d-%d"):format(path, sep, a, b)
  return (cfg.prefix or "") .. body .. (cfg.suffix or ""), a, b
end

--- Build the ref and write it to the configured registers.
--- @param overrides table|nil per-call config overrides
--- @return string|nil ref
function M.yank_range_ref(overrides)
  local cfg = vim.tbl_deep_extend("force", M.config, overrides or {})
  local ref = M.ref(overrides)
  if not ref then
    warn("No file name for this buffer")
    return nil
  end

  for _, reg in ipairs(cfg.registers) do
    vim.fn.setreg(reg, ref)
  end
  if cfg.notify then
    vim.notify(ref, vim.log.levels.INFO, { title = TITLE })
  end
  return ref
end

local BOOL = { ["true"] = true, ["false"] = false }
local ARG_VALUES = {
  path_style = { "relative", "absolute", "git", "home", "filename" },
  notify = { "true", "false" },
  base_dir = {},
  prefix = {},
  suffix = {},
  separator = {},
}

-- Parses `path_style=absolute prefix=@` into an overrides table.
local function parse_args(fargs)
  local overrides = {}
  for _, arg in ipairs(fargs) do
    local key, value = arg:match("^([%w_]+)=(.*)$")
    if not key or ARG_VALUES[key] == nil then
      error(("invalid argument %q (expected one of: %s)"):format(
        arg,
        table.concat(vim.tbl_keys(ARG_VALUES), ", ")
      ), 0)
    end
    if key == "notify" then
      if BOOL[value] == nil then
        error(("notify expects true or false, got %q"):format(value), 0)
      end
      overrides[key] = BOOL[value]
    else
      overrides[key] = value
    end
  end
  return overrides
end

local function complete(arg_lead)
  local key, partial = arg_lead:match("^([%w_]+)=(.*)$")
  if key and ARG_VALUES[key] then
    return vim.tbl_filter(function(v)
      return v:sub(1, #partial) == partial
    end, ARG_VALUES[key])
  end
  local keys = vim.tbl_keys(ARG_VALUES)
  table.sort(keys)
  return vim.tbl_filter(function(k)
    return k:sub(1, #arg_lead) == arg_lead
  end, vim.tbl_map(function(k)
    return k .. "="
  end, keys))
end

function M.create_command(name)
  if M._command and M._command ~= name then
    pcall(vim.api.nvim_del_user_command, M._command)
    M._command = nil
  end
  if not name then
    return
  end
  vim.api.nvim_create_user_command(name, function(opts)
    local ok, overrides = pcall(parse_args, opts.fargs)
    if not ok then
      warn(overrides)
      return
    end
    if opts.range > 0 then
      overrides.line1, overrides.line2 = opts.line1, opts.line2
    end
    M.yank_range_ref(overrides)
  end, {
    range = true,
    nargs = "*",
    complete = complete,
    desc = "Copy a path:line-range ref for a coding agent",
  })
  M._command = name
end

function M.setup(opts)
  M.config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})
  M.create_command(M.config.command)
end

return M

-- vimado/termname.lua — a terminal named by the program running in it (#710,
-- ADR 0031): a line of kittys reads "vi ht @g $" in the minimap and "nvim",
-- "htop", "ssh garden" on the tabs, chips and the windows list, not "kitty"
-- five times. The source is the window title: kitty's shell integration sets
-- it to the running command line, and to the cwd while the shell waits.
-- Pure: callers pass the class, the title and the `terminal` knob.
local luacompat = require("vimado.luacompat")
local utf8 = luacompat.utf8
local lineedit = require("vimado.lineedit")
local glyphs = require("vimado.glyphs")

local M = {}

-- program -> its minimap label (1-2 columns); a program not listed takes its
-- first two columns. `minimap.labels` rules with a `program` key come first.
M.PROGRAMS = {
  nvim = "vi", vim = "vi", vi = "vi", nvi = "vi", neovim = "vi",
  htop = "ht", btop = "bt", top = "tp", btm = "bt",
  less = "ls", man = "mn", git = "gt", lazygit = "lg", tig = "tg",
  tmux = "tx", python = "py", python3 = "py", ipython = "py",
  ranger = "fm", yazi = "fm", nnn = "fm", lf = "fm", mc = "fm",
}

-- the label of a shell waiting at its prompt
M.SHELL_LABEL = "$"

-- shells: their name alone is a prompt, not a program
M.SHELLS = { sh = true, bash = true, zsh = true, fish = true, dash = true, ksh = true, nu = true, xonsh = true }

-- words before the program that run it: "sudo htop" names htop
local WRAPPERS = { sudo = true, doas = true, exec = true, nohup = true, time = true, env = true, nice = true }

-- ssh options that take a value ("ssh -p 22 host": 22 is no host)
local SSH_ARG = {}
for f in ("BbcDEeFIiJLlmOoPpQRSWw"):gmatch(".") do SSH_ARG["-" .. f] = true end

-- the program of a `terminal` knob ("kitty", "/usr/bin/kitty -1"): its first
-- word's basename, lower case
function M.terminal_class(terminal)
  local first = type(terminal) == "string" and terminal:match("^%s*(%S+)") or nil
  return first and first:match("([^/]+)$"):lower() or nil
end

-- is a client of class `class` the `terminal`?
function M.is_terminal(class, terminal)
  local want = M.terminal_class(terminal)
  return want ~= nil and type(class) == "string" and class:lower() == want
end

local function words(s)
  local out = {}
  for w in s:gmatch("%S+") do out[#out + 1] = w end
  return out
end

-- ssh's host: the first word that is no option or option value, user@ dropped
local function ssh_host(args)
  local i = 1
  while i <= #args do
    local a = args[i]
    if SSH_ARG[a] then i = i + 2
    elseif a:sub(1, 1) == "-" then i = i + 1
    else return (a:gsub("^.*@", "")) end
  end
end

-- parse(title, class) -> what runs in a terminal titled `title`:
-- { program, app, rest } (app the short name: "nvim", "ssh garden"; rest the
-- title after the program's words), { shell = true, cwd? } at a prompt, or nil
-- when the title says nothing (empty, the class, the terminal's own name)
function M.parse(title, class)
  if type(title) ~= "string" then return nil end
  local t = title:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
  if t == "" or (type(class) == "string" and t:lower() == class:lower()) then return nil end
  -- vim's own title ("minimap.lua (~/dev) - NVIM", `set title`)
  local file, vim = t:match("^(.-)%s+%-%s+(N?VIM)$")
  if vim then return { program = vim:lower(), app = vim:lower(), rest = file } end
  -- "user@host: " before the command or cwd (kitty's shell integration, bash's
  -- default title)
  t = t:gsub("^[%w._-]+@[%w._-]+: ?", "")
  if t == "" then return { shell = true } end
  -- a prompt: the cwd ("~/dev", "/etc"); a lone absolute path reads as one
  if t:match("^~") or (t:match("^/") and not t:find(" ")) then
    return { shell = true, cwd = t }
  end
  local w = words(t)
  local i = 1
  while w[i] and (WRAPPERS[w[i]] or w[i]:match("^[%a_][%w_]*=")) do i = i + 1 end
  if not w[i] then return nil end
  local program = w[i]:match("([^/]+)$")
  if M.SHELLS[program] and not w[i + 1] then return { shell = true } end
  local args = {}
  for k = i + 1, #w do args[#args + 1] = w[k] end
  if program == "ssh" or program == "mosh" then
    local host = ssh_host(args)
    if host then return { program = program, app = program .. " " .. host, rest = "", host = host } end
  end
  return { program = program, app = program, rest = table.concat(args, " ") }
end

-- the first `cols` display columns of s (vimado/minimap.lua's cut)
local function cut(s, cols)
  if not utf8.len(s) then return nil end
  local n = 0
  for pos, cp in utf8.codes(s) do
    n = n + lineedit.width(cp)
    if n > cols then return s:sub(1, pos - 1) end
  end
  return s
end

-- label(p, rules) -> the minimap label of parse()'s result: a `program` rule
-- from minimap.labels (the user's, first match), else PROGRAMS, else ssh's
-- "@" + the host's first character, else the program's first two columns
function M.label(p, rules)
  if not p then return nil end
  if p.shell then return M.SHELL_LABEL end
  for _, r in ipairs(rules or {}) do
    if type(r) == "table" and r.program and r.program:lower() == p.program:lower() then return r.label end
  end
  local own = M.PROGRAMS[p.program:lower()]
  if own then return own end
  if p.host then return "@" .. (cut(p.host, 1) or "") end
  local l = cut(p.program, 2)
  return l ~= "" and l or nil
end

-- of(class, title, terminal, rules) -> a terminal client's name, or nil (not
-- the terminal, or its title says nothing): { program?, app?, rest?, shell?,
-- label } (label: the minimap's, see label())
function M.of(class, title, terminal, rules)
  if not M.is_terminal(class, terminal) then return nil end
  local p = M.parse(title, class)
  if not p then return nil end
  p.label = M.label(p, rules)
  return p
end

-- the text a chip shows: the program's short name and the rest of its line
-- ("nvim minimap.lua", "ssh garden"); a prompt its cwd, else the title
function M.chip(n, title)
  if not n then return title end
  if n.shell then return n.cwd or title end
  return n.rest ~= "" and (n.app .. " " .. n.rest) or n.app
end

-- client(c, cfg) -> of() for a client ({ class, name }) under the resolved
-- config (`terminal_names`, `terminal`, `minimap.labels`); nil when off
function M.client(c, cfg)
  if not cfg.terminal_names then return nil end
  return M.of(c.class, c.name, cfg.terminal, cfg.minimap and cfg.minimap.labels)
end

-- line(c, cfg) -> the name an unnamed line takes from its master c (#730):
-- a terminal's program ("nvim", "ssh garden") or its prompt's cwd, else the
-- class (nil when it has none)
function M.line(c, cfg)
  local n = M.client(c, cfg)
  return n and (n.app or n.cwd) or c.class
end

-- the glyph of a client: its program's (vimado/glyphs.lua apps) when it has
-- one, else its class's
function M.glyph(class, n)
  local own = n and n.program and glyphs.apps[n.program:lower()]
  return own or glyphs.app(class)
end

return M

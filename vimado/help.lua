-- vimado/help.lua — the docs opened from the palette (`help [doc [section]]`, `Zh`, #509): which
-- docs exist under the checkout, the `docs` knob's check, the viewer command line and the argv that
-- opens one in the terminal. Pure; vimado/modes/cmd.lua's open_doc runs it, vimado/rowsrc.lua shows the rows.
local M = {}

-- name: what `help <name>` takes; file: relative to the checkout.
M.DOCS = {
  { name = "readme", file = "README.md", label = "README" },
  { name = "install", file = "INSTALL.md", label = "INSTALL" },
  { name = "config", file = "docs/CONFIG.md", label = "CONFIG" },
  { name = "customizing", file = "docs/CUSTOMIZING.md", label = "CUSTOMIZING" },
  { name = "api", file = "docs/API.md", label = "API" },
  { name = "keybindings", file = "docs/KEYBINDINGS.md", label = "KEYBINDINGS" },
  { name = "themes", file = "docs/THEMES.md", label = "THEMES" },
  { name = "mcp", file = "docs/mcp.md", label = "mcp" },
  { name = "ai", file = "docs/ai.md", label = "AI" },
  { name = "migrating", file = "docs/MIGRATING.md", label = "MIGRATING" },
}

-- user docs under docs/ that `help` leaves out, with the reason (the spec walks
-- the dir and fails on a file that is neither here nor in M.DOCS)
M.EXCLUDED = {
  ["ASSETS.md"] = "the asset manifest (fonts, images), for maintainers",
  ["CREDITS.md"] = "credits, not a guide",
  ["awesome-git.md"] = "notes on awesome's development branch, for maintainers",
  ["BENCHMARKS.md"] = "how to run the benchmarks, for contributors",
  ["MAINTAINING.md"] = "packages and releases, for maintainers",
  ["MAKE.md"] = "make targets and variables, for contributors",
  ["somewm-tests.md"] = "testing vimado on somewm, for contributors",
}

M.KEYS = { viewer = true }
M.DEFAULT_VIEWER = "less -R"

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- root: the checkout dir (trailing /), exists(path) -> boolean -> the docs on disk, in order,
-- each { name, file, label, path }
function M.list(root, exists)
  local out = {}
  for _, d in ipairs(M.DOCS) do
    local path = root .. d.file
    if exists(path) then out[#out + 1] = { name = d.name, file = d.file, label = d.label, path = path } end
  end
  return out
end

-- over: the user's `docs` part, cfg: the merged one -> nil, or the error naming the key
function M.check(over, cfg)
  for k in pairs(over or {}) do
    if not M.KEYS[k] then return ("unknown key 'docs.%s' (one of: viewer)"):format(tostring(k)) end
  end
  if type(cfg) ~= "table" then return "'docs' must be a table" end
  local v = cfg.viewer
  if v ~= nil and (type(v) ~= "string" or trim(v) == "") then
    return "'docs.viewer' must be a non-empty command line (or unset for $PAGER, else less -R)"
  end
end

-- the viewer command line: the knob, else $PAGER, else less -R. env(name) -> string|nil
function M.viewer(cfg, env)
  local v = cfg and cfg.viewer
  if type(v) == "string" and trim(v) ~= "" then return trim(v) end
  local p = env("PAGER")
  if p and trim(p) ~= "" then return trim(p) end
  return M.DEFAULT_VIEWER
end

local function words(s)
  local w = {}
  for x in s:gmatch("%S+") do w[#w + 1] = x end
  return w
end

-- the heading of `text` (markdown, a string) that `section` words name: every word is a
-- case-insensitive substring of the heading, the shortest heading wins (`scratch` finds
-- "Scratchpads" before "Scratchpad entries"); fenced code is skipped. nil: no match
function M.heading(text, section)
  local ws = words((section or ""):lower())
  if #ws == 0 then return nil end
  local best, fenced = nil, false
  for line in (text .. "\n"):gmatch("(.-)\r?\n") do
    if line:match("^%s*```") or line:match("^%s*~~~") then
      fenced = not fenced
    elseif not fenced then
      local h = line:match("^#+%s+(.-)%s*#*%s*$")
      if h then
        local low, ok = h:lower(), true
        for _, w in ipairs(ws) do
          if not low:find(w, 1, true) then ok = false; break end
        end
        if ok and (not best or #h < #best) then best = h end
      end
    end
  end
  return best
end

-- a less search that lands on `heading`: less takes a regex, so the heading is escaped
function M.less_pattern(heading)
  return "^#+ +" .. heading:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?\\/{}|]", "\\%0")
end

local function is_less(word)
  return (word:match("[^/]+$") or word) == "less"
end

-- argv: terminal, "-e", the viewer's words, the path. `%s` in the viewer is the path's place (the
-- path stays one argv entry, never shell-parsed); without it the path comes last. `heading`
-- (optional) opens a `less` viewer at that heading (+/pattern); other viewers ignore it.
function M.argv(terminal, viewer, path, heading)
  local argv = words(terminal)
  argv[#argv + 1] = "-e"
  local vw, placed = words(viewer), false
  for i, w in ipairs(vw) do
    if w == "%s" then
      argv[#argv + 1] = path
      placed = true
    else
      argv[#argv + 1] = w
      if i == 1 and heading and is_less(w) then argv[#argv + 1] = "+/" .. M.less_pattern(heading) end
    end
  end
  if not placed then argv[#argv + 1] = path end
  return argv
end

-- `help`, `help <doc>`, `help <doc> <section...>` -> nil (not a help query) or { doc = word, section = text }.
-- A bare `help` is { doc = "" }
function M.parse(query)
  local q = query or ""
  local rest = q:match("^%s*help$") and "" or q:match("^%s*help%s+(.*)$")
  if not rest then return nil end
  local w = words(rest)
  local doc = (table.remove(w, 1) or ""):lower()
  return { doc = doc, section = table.concat(w, " ") }
end

-- the docs `p.doc` (a prefix of the name, or ""), each as { doc, section }; the exact name wins alone
function M.match(docs, p)
  local out = {}
  for _, d in ipairs(docs) do
    if d.name == p.doc then return { d } end
    if d.name:sub(1, #p.doc) == p.doc then out[#out + 1] = d end
  end
  return out
end

return M

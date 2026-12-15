-- vimado/apps.lua — the installed applications as palette rows (#248). Pure: no
-- AwesomeWM requires. vimado/appscan.lua feeds it menubar's parsed .desktop
-- entries (menubar.utils.parse_desktop_file: localized names, NoDisplay,
-- OnlyShowIn, Exec field codes and Terminal=true already applied).
local M = {}

local function rtrim(s) return s and (s:gsub("%s+$", "")) end

-- the desktop-file ID (XDG desktop entry spec): the path below its
-- applications dir, "/" -> "-" ("kde/foo.desktop" -> "kde-foo.desktop").
-- dir ends in "/"; nil when file isn't under it.
function M.desktop_id(file, dir)
  if not (file and dir) or file:sub(1, #dir) ~= dir then return nil end
  return (file:sub(#dir + 1):gsub("/", "-"))
end

-- where a TryExec value may live: itself when it holds a "/", else each
-- PATH dir (a ":" list) joined with it. The entry hides when none is an
-- executable (vimado/appscan.lua checks).
function M.tryexec_paths(tryexec, path)
  if tryexec:find("/", 1, true) then return { tryexec } end
  local out = {}
  for dir in (path or ""):gmatch("[^:]+") do out[#out + 1] = dir .. "/" .. tryexec end
  return out
end

-- parse_desktop_file entries, in XDG order, each with `id` (desktop_id) ->
-- { id?, name, cmdline, path?, generic?, keywords?, categories?, file }
-- sorted by name. The first entry per ID wins whether it shows or not, so a
-- user's copy in XDG_DATA_HOME (scanned first) replaces the system one, and
-- hides it with NoDisplay / Hidden=true. Shown entries need a name and a
-- command; one per name + command (menu_gen.generate's rule) across IDs.
function M.dedupe(entries)
  local out, ids, seen = {}, {}, {}
  for _, e in ipairs(entries or {}) do
    local first = true
    if e.id then
      first = not ids[e.id]
      ids[e.id] = true
    end
    local name, cmd = rtrim(e.Name), rtrim(e.cmdline)
    if first and e.show and not e.Hidden and name and name ~= "" and cmd and cmd ~= "" then
      local key = name .. "\0" .. cmd
      if not seen[key] then
        seen[key] = true
        out[#out + 1] = { id = e.id, name = name, cmdline = cmd, path = e.Path ~= "" and e.Path or nil,
          terminal = e.Terminal == true or nil,
          generic = e.GenericName, keywords = e.Keywords, categories = e.categories, file = e.file }
      end
    end
  end
  table.sort(out, function(a, b)
    local an, bn = a.name:lower(), b.name:lower()
    if an ~= bn then return an < bn end
    if a.name ~= b.name then return a.name < b.name end
    return a.cmdline < b.cmdline
  end)
  return out
end

-- freedesktop categories -> the Launcher card's glyph, word and nahui pictogram
-- (vimado/lineicons id), most specific first: an entry lists main and additional categories in any order
local KINDS = {
  { "TerminalEmulator", "▣", "shell", "terminal" },
  { "WebBrowser",       "◇", "web", "browser" },
  { "FileManager",      "◐", "files", "files" },
  { "Monitor",          "⌬", "sysinfo", "monitor" },
  { "TextEditor",       "▢", "editor", "editor" },
  { "IDE",              "▢", "editor", "editor" },
  { "AudioVideo",       "✦", "media", "music" },
  { "Audio",            "✦", "media", "music" },
  { "Video",            "✦", "media", "music" },
  { "Graphics",         "◇", "graphics", "app" },
  { "Network",          "◇", "net", "browser" },
  { "Development",      "▢", "dev", "editor" },
  { "Office",           "▢", "office", "notes" },
  { "Science",          "▣", "science", "terminal" },
  { "Education",        "▣", "science", "notes" },
  { "Game",             "✦", "games", "app" },
  { "Settings",         "⌬", "settings", "settings" },
  { "System",           "⌬", "system", "settings" },
  { "Utility",          "›", "utility", "app" },
}

function M.kind(categories)
  local has = {}
  for _, c in ipairs(categories or {}) do has[c] = true end
  for _, k in ipairs(KINDS) do
    if has[k[1]] then return k[2], k[3], k[4] end
  end
  return "›", "app", "app"
end

-- the command a pick runs: row.arg, or with alt (Shift+Enter) wrapped in
-- `terminal -e`, unless it runs in a terminal already: Terminal=true apps
-- (menubar wrapped them in utils.terminal) or a command that starts with it
function M.command(row, alt, terminal)
  local cmd = row.arg
  if not alt then return cmd end
  if (row.app and row.app.terminal) or cmd == terminal or cmd:sub(1, #terminal + 1) == terminal .. " " then
    return cmd
  end
  return terminal .. " -e " .. cmd
end

-- the key an app's launches count under: its desktop-file ID (two apps may
-- share a Name), the Name without one
function M.count_key(a) return a.id or a.name end

-- dedupe()d apps -> palette rows (vimado.menus). hint: "category" (the card's
-- manga `sub`: a word) or "generic" (nahui: GenericName, else the word).
-- `search`: the word, GenericName and Keywords, which a query also finds
-- whatever the hint shows. `count`: launches by count_key, else by Name
-- (menubar's own entries in menu_count_file).
function M.rows(list, hint, counts)
  counts = counts or {}
  local out = {}
  for _, a in ipairs(list or {}) do
    local glyph, word, icon = M.kind(a.categories)
    -- a GenericName that repeats the name (Bulk Rename) says nothing: the word
    local generic = a.generic ~= "" and a.generic ~= a.name and a.generic or nil
    local search = { word, a.generic or "" }
    for _, k in ipairs(a.keywords or {}) do search[#search + 1] = k end
    out[#out + 1] = { glyph = glyph, icon = icon, label = a.name, hint = hint == "generic" and generic or word,
      keys = {}, action = "spawn", arg = a.cmdline, app = a, search = table.concat(search, " "),
      count = counts[M.count_key(a)] or counts[a.name] or 0 }
  end
  return out
end

-- awesome's menubar launch counts (~/.cache/awesome/menu_count_file), kept in
-- its format: "key;count" per line. menubar keys by Name, vimado by count_key;
-- rows() reads both, so menubar's counts carry over
function M.parse_counts(text)
  local out = {}
  for line in (text or ""):gmatch("[^\n]+") do
    local name, n = line:match("^([^;]+);(%d+)$")
    if name then out[name] = tonumber(n) end
  end
  return out
end

function M.format_counts(counts)
  local names = {}
  for k in pairs(counts) do names[#names + 1] = k end
  table.sort(names)
  local out = {}
  for _, k in ipairs(names) do out[#out + 1] = ("%s;%d\n"):format(k, counts[k]) end
  return table.concat(out)
end

-- a name with ";" or a newline would corrupt the file: not counted
function M.bump(counts, name)
  if name and name ~= "" and not name:find("[;\n]") then counts[name] = (counts[name] or 0) + 1 end
  return counts
end

return M

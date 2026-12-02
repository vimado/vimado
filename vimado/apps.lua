-- vimado/apps.lua — the installed applications as palette rows (#248). Pure: no
-- AwesomeWM requires. vimado/appscan.lua feeds it menubar's parsed .desktop
-- entries (menubar.utils.parse_desktop_file: localized names, NoDisplay,
-- OnlyShowIn, Exec field codes and Terminal=true already applied).
local M = {}

local function rtrim(s) return s and (s:gsub("%s+$", "")) end

-- parse_desktop_file entries -> { name, cmdline, generic?, keywords?,
-- categories?, file } sorted by name. Shown entries with a name and a command
-- only, the first per name + command: XDG_DATA_HOME is scanned first, so a
-- user's copy hides the system one (menu_gen.generate's rule).
function M.dedupe(entries)
  local out, seen = {}, {}
  for _, e in ipairs(entries or {}) do
    local name, cmd = rtrim(e.Name), rtrim(e.cmdline)
    if e.show and name and name ~= "" and cmd and cmd ~= "" then
      local id = name .. "\0" .. cmd
      if not seen[id] then
        seen[id] = true
        out[#out + 1] = { name = name, cmdline = cmd, generic = e.GenericName, keywords = e.Keywords,
          categories = e.categories, file = e.file }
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

-- freedesktop categories -> the Launcher card's glyph and word, most specific
-- first: an entry lists main and additional categories in any order
local KINDS = {
  { "TerminalEmulator", "▣", "shell" },
  { "WebBrowser",       "◇", "web" },
  { "FileManager",      "◐", "files" },
  { "Monitor",          "⌬", "sysinfo" },
  { "TextEditor",       "▢", "editor" },
  { "IDE",              "▢", "editor" },
  { "AudioVideo",       "✦", "media" },
  { "Audio",            "✦", "media" },
  { "Video",            "✦", "media" },
  { "Graphics",         "◇", "graphics" },
  { "Network",          "◇", "net" },
  { "Development",      "▢", "dev" },
  { "Office",           "▢", "office" },
  { "Science",          "▣", "science" },
  { "Education",        "▣", "science" },
  { "Game",             "✦", "games" },
  { "Settings",         "⌬", "settings" },
  { "System",           "⌬", "system" },
  { "Utility",          "›", "utility" },
}

function M.kind(categories)
  local has = {}
  for _, c in ipairs(categories or {}) do has[c] = true end
  for _, k in ipairs(KINDS) do
    if has[k[1]] then return k[2], k[3] end
  end
  return "›", "app"
end

-- dedupe()d apps -> palette rows (vimado.menus). hint: "category" (the card's
-- manga `sub`: a word) or "generic" (nahui: GenericName, else the word)
function M.rows(list, hint)
  local out = {}
  for _, a in ipairs(list or {}) do
    local glyph, word = M.kind(a.categories)
    -- a GenericName that repeats the name (Bulk Rename) says nothing: the word
    local generic = a.generic ~= "" and a.generic ~= a.name and a.generic or nil
    out[#out + 1] = { glyph = glyph, label = a.name, hint = hint == "generic" and generic or word,
      keys = {}, action = "spawn", arg = a.cmdline, app = a }
  end
  return out
end

-- the n most launched rows (counts by label), ties in list order: the
-- palette's applications section before a query narrows it
function M.top(rows, counts, n)
  local idx = {}
  for i, r in ipairs(rows) do idx[i] = { r = r, i = i, c = counts[r.label] or 0 } end
  table.sort(idx, function(a, b)
    if a.c ~= b.c then return a.c > b.c end
    return a.i < b.i
  end)
  local out = {}
  for i = 1, math.min(n, #idx) do out[i] = idx[i].r end
  return out
end

-- awesome's menubar launch counts (~/.cache/awesome/menu_count_file), kept in
-- its format so counts carry over: "name;count" per line, keyed by Name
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

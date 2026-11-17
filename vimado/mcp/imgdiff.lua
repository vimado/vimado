-- vimado/mcp/imgdiff.lua — screenshot_diff's names and ImageMagick's answer.
-- Baselines are names, never paths: a file bin/capture-ui.sh wrote under
-- docs/screens/ ("screens/empty-tag.png", "screens/dpi/x.png") or a snapshot
-- this session saved ("snap/before"). Pure: no AwesomeWM requires.
local M = {}

M.FUZZ = "3%"  -- antialiasing and PNG8 quantisation (capture-ui.sh) aren't changes
M.MAX_SNAPS = 16  -- per display, on tmpfs beside the socket and the overlay

-- file names in the diff dir -> how many are snapshots
function M.count_snaps(names)
  local n = 0
  for _, f in ipairs(names) do if f:match("^snap%-[%w_%-]+%.png$") then n = n + 1 end end
  return n
end

-- a snapshot name -> nil, or why it isn't one
function M.check_snap(name)
  if type(name) ~= "string" or not name:match("^[%w_%-]+$") or #name > 32 then
    return "a snapshot name is 1..32 letters, digits, _ or -"
  end
end

-- "screens/<file>.png" | "screens/dpi/<file>.png" | "snap/<name>" ->
-- { kind = "screens"|"snap", rel = path under docs/screens/ or the name },
-- or nil and an error
function M.parse_baseline(s)
  local rel = s:match("^screens/(.+)$")
  if rel then
    local file = rel:match("^dpi/([^/]+)$") or rel:match("^([^/]+)$")
    if file and file:match("^[%w_%-][%w_.%-]*%.png$") then return { kind = "screens", rel = rel } end
    return nil, "a screens baseline is screens/<name>.png or screens/dpi/<name>.png"
  end
  local name = s:match("^snap/(.*)$")
  if name then
    local err = M.check_snap(name)
    if err then return nil, err end
    return { kind = "snap", rel = name }
  end
  return nil, "baseline is screens/<file>.png (docs/screens) or snap/<name> (a saved snapshot)"
end

-- `magick compare -metric AE` stderr and its exit code, for an image of
-- w*h pixels -> the fraction that differs (0..1), or nil and an error.
-- 7.1.2 prints "AE (normalised)", older 7.x only the count.
function M.parse_compare(err, code, w, h)
  if code ~= 0 and code ~= 1 then
    return nil, "magick compare failed: " .. (err or ""):gsub("%s+$", "")
  end
  local norm = (err or ""):match("%(([%d.e+-]+)%)")
  if norm then return tonumber(norm) end
  local ae = tonumber((err or ""):match("^%s*([%d.e+-]+)"))
  if not ae then return nil, "magick compare said: " .. tostring(err) end
  return ae / (w * h)
end

return M

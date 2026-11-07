-- vimado/mcp/widgettree.lua — a wibox hierarchy as JSON for vimado_widget_tree:
-- per node the widget name, declarative id, device geometry, and what the
-- runtime adapter reads off the widget (text, font, fg, bg). Capped at
-- MAX_NODES; text is clipped (a tasklist cell shows window titles).
-- Pure: no AwesomeWM requires. The hierarchy is duck-typed (wibox.hierarchy:
-- get_widget, get_children, get_size, get_matrix_to_device with
-- transform_rectangle), so specs pass tables.
local transport = require("vimado.mcp.transport")

local M = {}

M.MAX_NODES = 400
M.MAX_TEXT = 200

local function round(v) return math.floor(v + 0.5) end

-- hier: the root hierarchy node. describe(widget) -> { name, text?, font?,
-- fg?, bg?, by_id?, private? }, by_id being the widget's declarative id map
-- (awesome 4.3 keeps ids only there, on the root of each declarative block),
-- private marking text other programs wrote (a window title, the track).
-- opts: id (serialize the first subtree whose widget has this id), by_id
-- (the wibox's own map), max_nodes, reveal (show private text; else the node
-- says withheld).
-- -> { root, nodes, truncated } or nil, error
function M.walk(hier, describe, opts)
  opts = opts or {}
  local max = opts.max_nodes or M.MAX_NODES
  local ids, cache = {}, {}
  local function learn(by_id)
    for id, ws in pairs(by_id or {}) do
      for _, w in ipairs(ws) do ids[w] = ids[w] or id end
    end
  end
  local function info(w)
    local d = cache[w]
    if not d then
      d = describe(w) or {}
      cache[w] = d
      learn(d.by_id)
    end
    return d
  end
  learn(opts.by_id)

  -- preorder, so a block's ids are learnt before its children are seen
  local function find(h)
    local w = h:get_widget()
    info(w)
    if ids[w] == opts.id then return h end
    for _, c in ipairs(h:get_children()) do
      local hit = find(c)
      if hit then return hit end
    end
  end

  local count, truncated = 0, false
  local function node(h)
    if count >= max then truncated = true; return nil end
    count = count + 1
    local w = h:get_widget()
    local d = info(w)
    local width, height = h:get_size()
    local x, y, dw, dh = h:get_matrix_to_device():transform_rectangle(0, 0, width, height)
    local n = { name = d.name, id = ids[w], x = round(x), y = round(y), width = round(dw),
                height = round(dh), text = transport.clip(d.text, M.MAX_TEXT), font = d.font,
                fg = d.fg, bg = d.bg }
    if d.private and not opts.reveal and (n.text or "") ~= "" then n.text, n.withheld = nil, true end
    local kids = {}
    for _, c in ipairs(h:get_children()) do
      local k = node(c)
      if k then kids[#kids + 1] = k end
    end
    if #kids > 0 then n.children = kids end
    return n
  end

  local start = hier
  if opts.id then
    start = find(hier)
    if not start then return nil, "no widget with id '" .. opts.id .. "'" end
  end
  local root = node(start)
  return { root = root, nodes = count, truncated = truncated }
end

return M

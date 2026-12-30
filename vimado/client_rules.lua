-- vimado/client_rules.lua — the `client_rules` knob: user window rules that
-- vimado appends to its own and feeds to awful.rules / ruled.client.
-- Pure: no AwesomeWM requires.  vimado/init.lua resolves placement names and
-- screen references at runtime.
local M = {}

-- matchers a rule may set in rule / rule_any / except / except_any
M.MATCHERS = { class = true, instance = true, name = true, role = true, type = true }

-- top-level keys of one rule
M.RULE_KEYS = { rule = true, rule_any = true, except = true, except_any = true,
                properties = true }

-- data-only properties a user may set.  `screen` and `placement` are resolved
-- by vimado/init.lua; everything else is passed through as a boolean, number or
-- string.
M.PROPERTIES = {
  -- geometry
  x = "number", y = "number", width = "number", height = "number",
  -- appearance
  border_width = "number", border_color = "string", opacity = "number",
  -- state
  floating = "boolean", ontop = "boolean", above = "boolean", below = "boolean",
  maximized = "boolean", maximized_vertical = "boolean",
  maximized_horizontal = "boolean", fullscreen = "boolean", sticky = "boolean",
  hidden = "boolean", minimized = "boolean", urgent = "boolean",
  skip_taskbar = "boolean", titlebars_enabled = "boolean",
  size_hints_honor = "boolean",
  -- rules control
  focus = "boolean", raise = "boolean",
  new_tag = "boolean", switch_to_tags = "boolean",
  -- resolved by vimado/init.lua
  screen = "screen", placement = "placement",
}

-- properties awful.rules sets on the client and nothing reads, on awesome 4.3,
-- its development branch and somewm alike: refused with what to use instead
M.NO_EFFECT = {
  honor_size_hints = "awesome has no such property; use 'size_hints_honor'",
  master = "awesome ignores it in a rule; a 'rules' callback can call awful.client.setmaster(c)",
  slave = "awesome ignores it in a rule; a 'rules' callback can call awful.client.setslave(c)",
}

-- argument-free placement names that map to awful.placement.<name>
M.PLACEMENTS = {
  centered = true, center_vertical = true, center_horizontal = true,
  no_offscreen = true, no_overlap = true, under_mouse = true,
  next_to_mouse = true, maximize = true, closest_corner = true,
}

local function sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  return keys
end

local function one_of(set)
  local keys = sorted_keys(set)
  return table.concat(keys, ", ")
end

local function is_list(t)
  if type(t) ~= "table" then return false end
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  return n == #t
end

local function check_matcher(v, where)
  if type(v) == "string" then
    if v == "" then return ("%s must be a non-empty string or a list of strings"):format(where) end
    return nil
  end
  if not is_list(v) then
    return ("%s must be a string or a list of strings"):format(where)
  end
  if #v == 0 then return ("%s list must not be empty"):format(where) end
  for i, s in ipairs(v) do
    if type(s) ~= "string" or s == "" then
      return ("%s[%d] must be a non-empty string"):format(where, i)
    end
  end
end

-- nil or error string
function M.check(rules)
  if type(rules) ~= "table" then return "'client_rules' must be a table" end
  for k in pairs(rules) do
    if type(k) ~= "number" or k % 1 ~= 0 or k < 1 or k > #rules then
      return "'client_rules' must be a list of rules"
    end
  end
  for i, r in ipairs(rules) do
    local where = ("'client_rules[%d]'"):format(i)
    if type(r) ~= "table" then return where .. " must be a table" end
    for _, k in ipairs(sorted_keys(r)) do
      if not M.RULE_KEYS[k] then
        return ("%s: unknown field '%s' (one of: %s)"):format(where, k, one_of(M.RULE_KEYS))
      end
    end
    for _, kind in ipairs({ "rule", "rule_any", "except", "except_any" }) do
      local m = r[kind]
      if m ~= nil then
        if type(m) ~= "table" then
          return ("%s.%s must be a table of matchers"):format(where, kind)
        end
        for _, mk in ipairs(sorted_keys(m)) do
          if not M.MATCHERS[mk] then
            return ("%s.%s: unknown matcher '%s' (one of: %s)")
              :format(where, kind, mk, one_of(M.MATCHERS))
          end
          local err = check_matcher(m[mk], ("%s.%s.%s"):format(where, kind, mk))
          if err then return err end
        end
      end
    end
    local props = r.properties
    if props == nil then
      return ("%s: a rule needs a 'properties' table"):format(where)
    end
    if type(props) ~= "table" then
      return ("%s.properties must be a table"):format(where)
    end
    for _, pk in ipairs(sorted_keys(props)) do
      local want = M.PROPERTIES[pk]
      if M.NO_EFFECT[pk] then
        return ("%s.properties.%s: %s"):format(where, pk, M.NO_EFFECT[pk])
      end
      if not want then
        return ("%s.properties: unknown key '%s'"):format(where, pk)
      end
      local v = props[pk]
      if want == "boolean" and type(v) ~= "boolean" then
        return ("%s.properties.%s must be true or false"):format(where, pk)
      elseif want == "number" and type(v) ~= "number" then
        return ("%s.properties.%s must be a number"):format(where, pk)
      elseif want == "string" and type(v) ~= "string" then
        return ("%s.properties.%s must be a string"):format(where, pk)
      elseif want == "screen" and type(v) ~= "number" and type(v) ~= "string" then
        return ("%s.properties.%s must be a screen index (number) or name (string)")
          :format(where, pk)
      elseif want == "placement" then
        if type(v) ~= "string" then
          return ("%s.properties.%s must be a placement name"):format(where, pk)
        end
        if not M.PLACEMENTS[v] then
          return ("%s.properties.%s: unknown placement '%s' (one of: %s)")
            :format(where, pk, v, one_of(M.PLACEMENTS))
        end
      end
    end
  end
end

-- resolve one placement name against awful.placement; nil if unknown
function M.resolve_placement(name, awful)
  local p = awful and awful.placement and awful.placement[name]
  return p
end

-- resolve a screen reference (number = index, string = output name) to a
-- screen index; nil if not found.  awful.rules / ruled.client then read
-- screen[index].  The lookup is done lazily, when the function returned by
-- resolve() is called, so RandR changes are seen then.
function M.resolve_screen(ref, screen)
  if not screen then return nil end
  if type(ref) == "number" then
    return screen[ref] and ref or nil
  end
  if type(ref) == "string" then
    local i = 0
    for s in screen do
      i = i + 1
      if s.name == ref then return i end
      if s.outputs and s.outputs[ref] then return i end
    end
  end
end

-- convert the user rules into rules ready for awful.rules / ruled.client:
-- placement names -> awful.placement functions, screen refs -> functions that
-- look up the current screen index when the client is managed.
function M.resolve(rules, awful, screen)
  local out = {}
  for _, r in ipairs(rules or {}) do
    local copy = {}
    for k, v in pairs(r) do copy[k] = v end
    local props = copy.properties
    if props then
      local new = {}
      for pk, pv in pairs(props) do
        if pk == "placement" then
          new[pk] = M.resolve_placement(pv, awful)
        elseif pk == "screen" then
          local ref = pv
          new[pk] = function(_) return M.resolve_screen(ref, screen) end
        else
          new[pk] = pv
        end
      end
      copy.properties = new
    end
    out[#out + 1] = copy
  end
  return out
end

return M

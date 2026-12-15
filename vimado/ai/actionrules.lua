-- vimado/ai/actionrules.lua — what vimado/ai/actions.lua decides before it touches
-- a window: which clients an action means, how a value is read, what the
-- confirm prompt says. Pure.
local M = {}

-- LLMs rarely get WM_CLASS casing right ("xterm" vs "XTerm")
local function same_class(a, b) return tostring(a):lower() == tostring(b):lower() end

-- the clients `params` names: by window id alone when given, else by class or
-- name; all of them without a matcher. id_of(c) -> its window id.
function M.match(clients, params, id_of)
  local out = {}
  for _, c in ipairs(clients) do
    local hit
    if params.window then
      hit = id_of(c) == params.window
    elseif params.class or params.name then
      hit = params.class and same_class(c.class, params.class) or params.name and c.name == params.name
    else
      hit = true
    end
    if hit then out[#out + 1] = c end
  end
  return out
end

-- as match, but raises instead of returning nothing: a bad match must show an
-- error, not a false "Done.". Only a caller passing all_ok may act on every
-- client when no matcher is given; otherwise an empty `{}` from the LLM would
-- e.g. close every window.
function M.require_clients(clients, params, id_of, all_ok)
  if not all_ok and not (params.window or params.class or params.name) then
    error("no client specified: give window, class or name", 0)
  end
  local found = M.match(clients, params, id_of)
  if #found == 0 then
    error(("no matching client (window=%s class=%s name=%s)"):format(
      tostring(params.window), tostring(params.class), tostring(params.name)), 0)
  end
  return found
end

-- LLMs often send numbers as strings ("3"): follow the type of the old value
function M.coerce(value, old)
  if type(old) == "number" then return tonumber(value) or value end
  return value
end

-- the question asked before an action runs
function M.confirm_text(name, params)
  local args = ""
  if params then
    local parts = {}
    for k, v in pairs(params) do parts[#parts + 1] = k .. "=" .. tostring(v) end
    args = " (" .. table.concat(parts, ", ") .. ")"
  end
  return ("Execute action `%s`%s?"):format(name, args)
end

return M

-- vimado/guard.lua — runs user functions so one raising never breaks vimado
-- (ADR 0029). `protect` is the xpcall vimado/userkeys.lua used to inline;
-- `wrap` makes a function vimado hands to awesome (a rule callback): it logs
-- every error, toasts the first per site, and returns nothing on failure.
-- Pure: the log and the toast are injected (`opts.warn`, `opts.toast`) and
-- default to gears.debug / compat.notify, required on first use.
local unpack = require("vimado.luacompat").unpack

local M = {}

-- fn, ... -> true, results... | false, { msg, trace }
function M.protect(fn, ...)
  return xpcall(fn, function(e)
    return { msg = tostring(e), trace = debug.traceback(tostring(e), 2) }
  end, ...)
end

-- "rules[2].callback (/home/me/.config/vimado/rules.lua:7)": the knob path plus
-- where the function was defined, so the user's module shows
function M.site(fn, knob)
  local info = debug.getinfo(fn, "S")
  if not info or info.what == "C" then return knob end
  return ("%s (%s:%d)"):format(knob, info.short_src, info.linedefined)
end

local seen = {}

-- forget the sites already toasted (a restart is a new session anyway; specs)
function M.reset() seen = {} end

local function default_warn(msg)
  require("gears").debug.print_warning(msg)
end

local function default_toast(title, text)
  local naughty = require("naughty")
  require("vimado.compat").notify{ preset = naughty.config.presets.critical,
    title = title, text = text }
end

-- Why wrap a rule callback: awesome 4.3's awful.rules.execute already runs
-- callbacks under gears.protected_call, so a raising one never aborts the
-- manage chain there. The wrap adds the site name and the one toast. Function-
-- valued rule *properties* are called unprotected on 4.3: one raising aborts
-- that client's remaining rule run, so those are wrapped too.
-- fn, knob [, { title, warn, toast, site }] -> function(...) running fn guarded.
-- A function vimado calls (not one the user pressed) toasts once per site.
-- `site` names it instead (fn being vimado's wrapper around the user's function).
function M.wrap(fn, knob, opts)
  opts = opts or {}
  local site = opts.site or M.site(fn, knob)
  return function(...)
    local res = { M.protect(fn, ...) }
    if res[1] then return unpack(res, 2) end
    local err = res[2]
    ;(opts.warn or default_warn)(("vimado: %s: %s"):format(site, err.trace))
    if not seen[site] then
      seen[site] = true
      ;(opts.toast or default_toast)(opts.title or "vimado", ("%s: %s"):format(site, err.msg))
    end
  end
end

return M

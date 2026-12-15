-- bin/test-luajit.lua — busted under LuaJIT, its failures grouped by cause.
-- Usage: luajit bin/test-luajit.lua [busted args] (make test-luajit BUSTED_ARGS=...);
-- `-o plainTerminal` gives busted's own report, one entry per failed test.
local function die(...)
  io.stderr:write("test-luajit: ", ...)
  io.stderr:write("\n")
  os.exit(2)
end

if not rawget(_G, "jit") then die("run me with luajit, not ", _VERSION) end

-- /usr/bin/busted is bound to the distro's newest Lua; LuaJIT needs the 5.1 modules
for _, mod in ipairs({ "busted.runner", "cliargs", "lfs", "luassert", "mediator", "pl.path", "say", "system", "term" }) do
  local ok, err = pcall(require, mod)
  if not ok then
    die("can't load ", mod, ": ", tostring(err):match("^[^\n]*"),
      "\ninstall busted for Lua 5.1 (Arch: lua51-busted), or point LUA_PATH / LUA_CPATH at a 5.1 rock tree")
  end
end

-- With lgi for 5.1 installed vimado/digitrow.lua gets a real Gdk, and Gdk.init exits the
-- whole run when there is no display. `make test` has no lgi either.
package.preload.lgi = function() error("lgi is hidden in unit tests", 0) end

-- the innermost `file.lua:line: message` of a failure; nil for a module that only
-- failed because an earlier require of it did
local function cause(message)
  local last
  for line in tostring(message):gmatch("[^\n]+") do
    local at = line:match("[%w_%-/]+%.lua:%d+: .+")
    if at and not at:find(":%d+: in ") then last = at:gsub("^/", "") end
  end
  if last and last:find("loop or previous error loading module", 1, true) then return nil end
  return last or tostring(message):match("^[^\n]*")
end

package.preload["vimado-luajit-report"] = function()
  return function()
    local busted = require("busted")
    local handler = require("busted.outputHandlers.base")()
    handler.suiteEnd = function()
      local counts, order, cascades = {}, {}, 0
      for _, list in ipairs({ handler.errors, handler.failures }) do
        for _, f in ipairs(list) do
          local c = cause(f.message)
          if not c then
            cascades = cascades + 1
          else
            if not counts[c] then order[#order + 1] = c end
            counts[c] = (counts[c] or 0) + 1
          end
        end
      end
      table.sort(order, function(a, b)
        if counts[a] ~= counts[b] then return counts[a] > counts[b] end
        return a < b
      end)
      for _, c in ipairs(order) do print(("%5d  %s"):format(counts[c], c)) end
      if cascades > 0 then print(("%5d  (a module that had already failed to load)"):format(cascades)) end
      print(("test-luajit: %d passed, %d failed, %d errors, %d causes (%s)"):format(
        handler.successesCount, handler.failuresCount, handler.errorsCount, #order, jit.version))
      return nil, true
    end
    busted.subscribe({ "suite", "end" }, handler.suiteEnd)
    return handler
  end
end

require("busted.runner")({ standalone = false, output = "vimado-luajit-report" })

-- vimado/power.lua's button commands against stubbed awful: a trial window (a
-- nested vimado) must never power off, suspend or lock the real machine. The
-- dialog itself is drawn and pressed in spec/mcp/integration/run_palette.sh.
describe("power.run", function()
  local STUBS = { "awful", "wibox", "gears", "vimado.compat", "vimado.ink", "vimado.ui", "vimado.draw" }
  local saved, getenv, env, ran, toasts, power

  before_each(function()
    saved, getenv, env, ran, toasts = {}, os.getenv, {}, {}, {}
    for _, m in ipairs(STUBS) do saved[m] = package.loaded[m]; package.loaded[m] = {} end
    package.loaded["awful"] = { spawn = { with_shell = function(cmd) ran[#ran + 1] = cmd end } }
    package.loaded["gears"] = { string = { xml_escape = function(s) return (s:gsub("&", "&amp;")) end } }
    package.loaded["vimado.compat"] = { notify = function(a) toasts[#toasts + 1] = a.text end }
    package.loaded["vimado.power"] = nil
    power = require("vimado.power")
    os.getenv = function(k) return env[k] end -- luacheck: ignore
  end)

  after_each(function()
    os.getenv = getenv -- luacheck: ignore
    for _, m in ipairs(STUBS) do package.loaded[m] = saved[m] end
    package.loaded["vimado.power"] = nil
  end)

  it("runs the command in a real session", function()
    power.run("systemctl poweroff")
    assert.are.same({ "systemctl poweroff" }, ran)
    assert.are.same({}, toasts)
  end)

  it("names it in a toast instead in a trial window, a user's own command too", function()
    for _, e in ipairs{ { VIMADO_SESSION = "0" }, { VIMADO_SESSION = "1", VIMADO_NESTED = "1" } } do
      env, toasts = e, {}
      power.run("systemctl poweroff")
      power.run("sync && my-halt")
      assert.are.same({}, ran)
      assert.are.equal(2, #toasts)
      assert.is_truthy(toasts[1]:find("trial window", 1, true))
      assert.is_truthy(toasts[1]:find("systemctl poweroff", 1, true))
      assert.is_truthy(toasts[2]:find("sync &amp;&amp; my-halt", 1, true))
    end
  end)
end)

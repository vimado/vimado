local agent = require("vimado.agent")
local policy = require("vimado.mcp.policy")

local role = { agent = "#agent", danger = "#danger", wibar_fg = "#wfg", wibar_bg = "#wbg",
               fg_3 = "#fg3", tag_fg_empty = "#empty" }

describe("agent.VERB", function()
  it("covers exactly the act, screen and danger tools", function()
    local want = {}
    for _, tier in ipairs({ "act", "screen", "danger" }) do
      for _, n in ipairs(policy.TIERS[tier]) do want[n] = true end
    end
    for n in pairs(agent.VERB) do assert.is_true(want[n], n) end
    for n in pairs(want) do assert.is_string(agent.VERB[n], n) end
  end)
end)

describe("agent machine", function()
  local m
  before_each(function() m = agent.new() end)

  it("listens with no agents", function()
    assert.are.equal("listening", m:state(0).state)
  end)

  it("is connected with an agent, and counts them", function()
    m:agents(2)
    assert.are.same({ state = "connected", count = 2 }, m:state(0))
  end)

  it("acts on an act call and holds it 1.2s after the last", function()
    m:agents(1)
    m:call("move_window", 10)
    assert.are.same({ state = "acting", verb = "move", count = 1 }, m:state(10))
    m:call("kill_window", 11)
    assert.are.equal("kill", m:state(12.1).verb)
    assert.are.equal("connected", m:state(12.25).state)
  end)

  it("ignores read and dev calls, but remembers them as last", function()
    m:agents(1)
    m:call("list_windows", 5)
    m:call("set_screen_size", 5)
    assert.are.equal("connected", m:state(5).state)
    assert.are.equal("set_screen_size", m.last.name)
  end)

  it("shows a denial for 4s, over acting", function()
    m:agents(1)
    m:call("move_window", 0)
    m:deny("spawn", 0.5)
    assert.are.equal("denied", m:state(0.6).state)
    assert.are.equal("denied", m:state(4.4).state)
    assert.are.equal("connected", m:state(4.5).state)
  end)

  it("stays in error after a failed start", function()
    m:fail()
    m:deny("spawn", 0)
    assert.are.equal("error", m:state(100).state)
    assert.is_nil(m:next_change(0))
  end)

  it("says when the state can next change", function()
    assert.is_nil(m:next_change(0))
    m:call("view_tag", 10)
    assert.are.near(1.2, m:next_change(10), 1e-9)
    m:deny("spawn", 10.5)
    assert.are.near(0.7, m:next_change(10.5), 1e-9)
    assert.are.near(3.3, m:next_change(11.2), 1e-9)
    assert.is_nil(m:next_change(15))
  end)

  it("builds the tooltip from names only", function()
    m:agents(2)
    assert.are.equal("2 agents · allow read, act", m:tooltip(0, { "read", "act" }))
    m:call("move_window", 10)
    assert.are.equal("2 agents · allow read, act · last: move_window 3s ago",
      m:tooltip(13.7, { "read", "act" }))
    m:agents(1)
    assert.are.equal("1 agent · allow read · last: move_window 2m ago", m:tooltip(130, { "read" }))
  end)
end)

describe("agent.style", function()
  local function st(state, extra)
    local t = { state = state, count = 1 }
    for k, v in pairs(extra or {}) do t[k] = v end
    return t
  end

  it("nahui: a ring with no label while listening", function()
    assert.are.same({ dot = { ring = "#fg3" } }, agent.style(st("listening"), "nahui", role))
  end)
  it("nahui: an agent dot and the word, with a count", function()
    assert.are.same({ label = "Agent ×2", fg = "#wfg", dot = { fill = "#agent" }, pulse = false },
      agent.style(st("connected", { count = 2 }), "nahui", role))
  end)
  it("nahui: the capitalised verb and a pulse while acting", function()
    assert.are.same({ label = "Move", fg = "#wfg", dot = { fill = "#agent" }, pulse = true },
      agent.style(st("acting", { verb = "move" }), "nahui", role))
  end)
  it("nahui: danger dot and label when denied or failed", function()
    assert.are.same({ label = "Denied", fg = "#danger", dot = { fill = "#danger" } },
      agent.style(st("denied"), "nahui", role))
    assert.are.equal("MCP error", agent.style(st("error"), "nahui", role).label)
  end)
  it("manga: a bare glyph in tag-fg-empty while listening", function()
    assert.are.same({ label = "⇄", fg = "#empty" }, agent.style(st("listening"), "manga", role))
  end)
  it("manga: the inverted chip with an agent rule", function()
    assert.are.same({ label = "⇄ agent", fg = "#wbg", chip = { bg = "#wfg", rule = "#agent" } },
      agent.style(st("connected"), "manga", role))
    assert.are.equal("⇄ resize", agent.style(st("acting", { verb = "resize" }), "manga", role).label)
  end)
  it("manga: a bold danger chip with no rule when denied or failed", function()
    assert.are.same({ label = "⇄ denied", fg = "#wfg", bold = true, chip = { bg = "#danger" } },
      agent.style(st("denied"), "manga", role))
    assert.are.equal("⇄ mcp error", agent.style(st("error"), "manga", role).label)
  end)
end)

describe("agent.refusal", function()
  it("merges denials within 10s of the previous one", function()
    local r = agent.refusal(nil, "spawn", 0)
    assert.are.same({ name = "spawn", count = 1, at = 0, merged = false, reason = "allow" }, r)
    r = agent.refusal(r, "kill_window", 9)
    r = agent.refusal(r, "spawn", 18)
    assert.are.same({ name = "spawn", count = 3, at = 18, merged = true, reason = "allow" }, r)
    assert.is_false(agent.refusal(r, "spawn", 28.5).merged)
  end)
  it("tells not-allowed from not-served, and mixes them when merged", function()
    local r = agent.refusal(nil, "set_screen_size", 0, "served")
    assert.are.equal("served", r.reason)
    assert.are.equal("served", agent.refusal(r, "set_screen_size", 1, "served").reason)
    assert.are.equal("mixed", agent.refusal(r, "spawn", 1, "allow").reason)
    assert.are.equal("set_screen_size was refused. It isn't served here (needs VIMADO_NESTED=1).",
      agent.refusal_text(r, "nahui"))
    assert.matches("not served here", agent.refusal_text(r, "manga"))
    assert.matches("not in mcp%.allow", agent.refusal_text({ name = "spawn", count = 1, reason = "allow" }, "manga"))
    assert.matches("aren't allowed, or aren't served", agent.refusal_text({ name = "x", count = 2, reason = "mixed" }, "nahui"))
  end)
  it("keeps the toast up longer than the merge window", function()
    assert.is_true(agent.REFUSAL_TOAST > agent.MERGE)
    -- the last denial that still merges happens before its predecessor's toast expires
    local r = agent.refusal(agent.refusal(nil, "spawn", 0), "spawn", agent.MERGE)
    assert.is_true(r.merged)
    assert.is_true(r.at - 0 < agent.REFUSAL_TOAST)
  end)
  it("words one or many", function()
    assert.are.equal("kill_window was refused. It isn't in mcp.allow.",
      agent.refusal_text({ name = "kill_window", count = 1 }, "nahui"))
    assert.matches("^3 calls refused, last spawn%.", agent.refusal_text({ name = "spawn", count = 3 }, "manga"))
  end)
end)

describe("agent.served_allow", function()
  it("lists only the allow entries that serve a tool", function()
    local set = { list_windows = true, move_window = true }
    assert.are.same({ "read", "act", "move_window" },
      agent.served_allow({ "read", "dev", "act", "move_window", "set_screen_size" }, set))
  end)
end)

describe("agent.toast_line", function()
  it("names the pid in nahui, not in manga", function()
    assert.are.equal("Asked firefox (pid 4121) to close.", agent.toast_line("nahui", "agent_closed", "firefox", 4121))
    assert.are.equal("Started xterm.", agent.toast_line("nahui", "agent_started", "xterm", nil))
    assert.are.equal("asked firefox to close. (´-﹏-`；)", agent.toast_line("manga", "agent_closed", "firefox", 4121))
  end)
end)

describe("agent.toast_style", function()
  local r = { danger = "#d", danger_soft = "#ds", fg_1 = "#f1", fg_2 = "#f2", surface_4 = "#s4", border_raised = "#b",
              accent = "#a", accent_fg = "#af" }
  it("paints a danger call in danger, in both skins", function()
    for _, skin in ipairs({ "manga", "nahui" }) do
      local st = agent.toast_style("danger", skin, r)
      assert.are.same({ "#d", "#ds", "#f1", "#s4", "#f2" }, { st.edge, st.head_bg, st.head_fg, st.body_bg, st.body_fg })
    end
  end)
  it("paints an alert head per skin: manga on accent, nahui in danger on the body", function()
    local m = agent.toast_style("alert", "manga", r)
    assert.are.same({ "#b", "#a", "#af" }, { m.edge, m.head_bg, m.head_fg })
    local n = agent.toast_style("alert", "nahui", r)
    assert.are.same({ "#b", "#s4", "#d", "#d" }, { n.edge, n.head_bg, n.head_fg, n.mood })
  end)
end)

describe("agent.same", function()
  it("tells a repaint-worthy change from a poll", function()
    local m = agent.new()
    m:agents(1)
    local before = m:state(10)
    m:call("list_windows", 10)  -- no VERB: the cell shows the same
    assert.is_true(agent.same(before, m:state(10)))
    m:call("move_window", 10)
    assert.is_false(agent.same(before, m:state(10)))
    local acting = m:state(10)
    m:call("move_window", 10.5)  -- still acting, same verb
    assert.is_true(agent.same(acting, m:state(10.5)))
    m:agents(2)
    assert.is_false(agent.same(acting, m:state(10.5)))
  end)
end)

describe("agent.program", function()
  it("names the basename, also behind trailing slashes", function()
    assert.are.equal("kitty", agent.program("/usr/bin/kitty"))
    assert.are.equal("kitty", agent.program("kitty"))
    assert.are.equal("apps", agent.program("/opt/apps/"))
    assert.is_nil(agent.program("/"))
    assert.is_nil(agent.program(""))
    assert.is_nil(agent.program(nil))
  end)
end)

describe("agent.MOOD (#479)", function()
  it("maps each mood to a line icon id", function()
    assert.are.same({ agent_closed = "closed", agent_started = "marked", agent_refused = "refused" }, agent.MOOD)
  end)
end)

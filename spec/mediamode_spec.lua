package.path = "./?.lua;./?/init.lua;" .. package.path
local media = require("vimado.media")
local mediamode = require("vimado.mediamode")
local modal = require("vimado.modal")
local tokens = require("vimado.tokens")

describe("vimado.media argv (#165)", function()
  it("builds mpd argv, never a shell string", function()
    assert.are.same({ "mpc", "-q", "toggle" }, media.mpd_argv("toggle"))
    assert.are.same({ "mpc", "-q", "seek", "+5%" }, media.mpd_argv("seek", 5))
    assert.are.same({ "mpc", "-q", "seek", "-5%" }, media.mpd_argv("seek", -5))
    assert.are.same({ "mpc", "-q", "volume", "-5" }, media.mpd_argv("volume", -5))
    assert.are.same({ "mpc", "-q", "random" }, media.mpd_argv("random"))
    assert.are.same({ "mpc", "-q", "repeat" }, media.mpd_argv("repeat"))
    assert.are.same({ "mpc", "listall" }, media.mpd_argv("listall"))
  end)

  it("keeps a library path with quotes and spaces as one argument", function()
    local p = "Artist/it's a \"track\" $(x).flac"
    assert.are.same({ "mpc", "-q", "add", p }, media.mpd_argv("add", p))
  end)

  it("builds playerctl fallbacks where MPRIS can do it", function()
    assert.are.same({ "playerctl", "play-pause" }, media.playerctl_argv("toggle"))
    assert.are.same({ "playerctl", "previous" }, media.playerctl_argv("prev"))
    assert.are.same({ "playerctl", "position", "10+" }, media.playerctl_argv("seek", 5))
    assert.are.same({ "playerctl", "volume", "0.05-" }, media.playerctl_argv("volume", -5))
    assert.are.same({ "playerctl", "shuffle", "Toggle" }, media.playerctl_argv("random"))
    assert.is_nil(media.playerctl_argv("repeat"))
    assert.is_nil(media.playerctl_argv("listall"))
  end)

  it("rejects an unknown mpd action", function()
    assert.has_error(function() media.mpd_argv("rewind") end)
  end)
end)

describe("vimado.media library search (#248)", function()
  it("turns listall output into one pick row per path", function()
    local rows = media.library_rows("a/b.flac\n\n  \nc d/é.mp3\n")
    assert.are.equal(2, #rows)
    assert.are.same({ glyph = "✦", icon = "music", label = "c d/é.mp3", path = "c d/é.mp3", keys = {} }, rows[2])
    assert.are.same({}, media.library_rows(nil))
  end)

  it("shows a path that isn't UTF-8 with U+FFFD, and keeps it raw for mpc add", function()
    local row = media.library_rows("caf\xe9/a\xff.flac\n")[1]
    assert.are.equal("caf\u{FFFD}/a\u{FFFD}.flac", row.label)
    assert.are.equal("caf\xe9/a\xff.flac", row.path)
    assert.are.equal("まんが \u{FFFD}", media.utf8_clean("まんが \x81"))
    assert.are.equal("ok", media.utf8_clean("ok"))
  end)

  it("replaces the queue with the pick and plays, as argvs", function()
    assert.are.same({ { "mpc", "-q", "clear" }, { "mpc", "-q", "add", "a b.flac" }, { "mpc", "-q", "play" } },
      media.play_argvs("a b.flac"))
  end)
end)

describe("media mode keytable (#165)", function()
  local calls, kt
  before_each(function()
    calls = {}
    local function rec(name) return function(...) calls[#calls + 1] = { name, ... } end end
    kt = mediamode.keytable({ seek = rec("seek"), volume = rec("volume"), random = rec("random"),
      repeat_ = rec("repeat"), toggle = rec("toggle"), next = rec("next"), prev = rec("prev"),
      search = rec("search") })
  end)

  -- feed one key; run the actions the automaton returns
  local function press(state, key)
    local st, actions = modal.feed(state, {}, key, "press")
    for _, a in ipairs(actions) do if a.kind == "run" then a.fn({}) end end
    return st, actions
  end

  it("binds the issue's keys", function()
    local st = modal.start(kt)
    for _, k in ipairs({ "h", "l", "j", "k", "r", "R", " ", "n", "p" }) do st = press(st, k) end
    assert.are.same({
      { "seek", -5 }, { "seek", 5 }, { "volume", -5 }, { "volume", 5 }, { "random" },
      { "repeat" }, { "toggle" }, { "next" }, { "prev" },
    }, calls)
  end)

  it("binds space by keysym name as well", function()
    press(modal.start(kt), "space")
    assert.are.same({ { "toggle" } }, calls)
  end)

  it("search runs and exits the mode, so the palette gets the keys", function()
    local _, actions = press(modal.start(kt), "/")
    assert.are.same({ { "search" } }, calls)
    local exits = false
    for _, a in ipairs(actions) do if a.kind == "exit" then exits = true end end
    assert.is_true(exits)
  end)

  it("takes its colour from the mode-media token in every theme", function()
    for id, t in pairs(tokens.themes) do assert.is_string(t.mode_media, id) end
  end)
end)

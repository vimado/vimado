local utf8 = require("vimado.luacompat").utf8
local rowsrc = require("vimado.rowsrc")
local skin = require("vimado.skin")

local T = skin.strings.manga

describe("rowsrc.score", function()
  it("ranks a class match above a name match, both above either", function()
    assert.are.equal(2, rowsrc.score("fire", "Firefox", "docs"))
    assert.are.equal(1, rowsrc.score("fire", "kitty", "firewall notes"))
    assert.are.equal(3, rowsrc.score("fire", "Firefox", "firefox - home"))
    assert.is_nil(rowsrc.score("zzz", "Firefox", "home"))
  end)

  it("is case-insensitive and never a Lua pattern", function()
    assert.are.equal(2, rowsrc.score("FIRE", "firefox", ""))
    assert.is_nil(rowsrc.score(".*", "firefox", "home"))
    assert.are.equal(1, rowsrc.score("a.b", "x", "a.b"))
    assert.are.equal(0, rowsrc.score("", "x", "y"))
  end)
end)

describe("rowsrc.windows", function()
  local data = {
    clients = {
      { name = "notes", class = "kitty", tag = 2, ref = "c1" },
      { name = "kitty config", class = "Alacritty", tag = 1, ref = "c2" },
      { name = "build", class = "kitty", tag = 12, ref = "c3" },
      { name = "Kitty docs", class = "firefox", tag = 3, ref = "c4" },
    },
    tags = { { name = "dev", index = 1, ref = "t1" }, { name = "kitties", index = 2, ref = "t2" } },
  }

  it("orders by score, then name, then input order", function()
    local out = rowsrc.windows(data, "kitty", T)
    local refs = {}
    for _, it in ipairs(out[1].items) do refs[#refs + 1] = it.op.client end
    -- class match (2): build, notes; name match (1): "kitty config", "Kitty docs"
    assert.are.same({ "c3", "c1", "c2", "c4" }, refs)
  end)

  it("shows nothing for an empty query and drops empty sections", function()
    assert.are.same({}, rowsrc.windows(data, "", T))
    assert.are.same({}, rowsrc.windows(data, "   ", T))
    assert.are.same({}, rowsrc.windows(data, "nomatch", T))
  end)

  it("jumps with the client ref and a mod+tag chip for tags 1..9", function()
    local out = rowsrc.windows(data, "notes", T)
    local it = out[1].items[1]
    assert.are.equal("jump", it.op.kind)
    assert.are.equal("c1", it.op.client)
    assert.are.same({ "mod", "2" }, it.keys)
    local big = rowsrc.windows(data, "build", T)[1].items[1]
    assert.are.same({}, big.keys)
  end)

  it("gives tags past 9 no mod chip", function()
    local out = rowsrc.windows({ tags = { { name = "extra", index = 10, ref = "t10" } } }, "extra", T)
    assert.are.same({}, out[1].items[1].keys)
  end)

  it("lists matching tags after the clients", function()
    local out = rowsrc.windows(data, "kitt", T)
    assert.are.equal(T.pal_windows, out[1].title)
    assert.are.equal(T.pal_tags, out[2].title)
    assert.are.same({ kind = "view", tag = "t2" }, out[2].items[1].op)
  end)
end)

describe("rowsrc.parse_ps trailing space", function()
  it("keeps a name exactly, spaces included, and skips blank lines", function()
    assert.are.same({ { name = "a b ", count = 1 } }, rowsrc.parse_ps("a b \n   \n"))
  end)
end)

describe("rowsrc.parse_ps", function()
  it("counts duplicates, sorts, and drops blanks, options and control bytes", function()
    local procs = rowsrc.parse_ps("zsh\nfirefox\n\nfirefox\n-rf\nbad\27x\nkitty\n")
    assert.are.same({
      { name = "firefox", count = 2 }, { name = "kitty", count = 1 }, { name = "zsh", count = 1 },
    }, procs)
  end)
end)

describe("rowsrc.wants_procs", function()
  it("is true only where rowsrc.kill can show rows", function()
    assert.is_true(rowsrc.wants_procs("kill fi"))
    assert.is_true(rowsrc.wants_procs("  kill  fire"))
    for _, q in ipairs({ "", "fire", "kill", "kill ", "kill f", "killfire" }) do
      assert.is_false(rowsrc.wants_procs(q))
    end
    assert.is_false(rowsrc.wants_procs(nil))
  end)
end)

describe("rowsrc.own_procs", function()
  it("keeps only the accepted pids: their names, and the pids by name", function()
    local names, pids = rowsrc.own_procs("    7 xterm\n  812 firefox\n 1813 a b \n  814 xterm\n",
      function(pid) return pid ~= 812 end)
    assert.are.same({ { name = "a b ", count = 1 }, { name = "xterm", count = 2 } }, rowsrc.parse_ps(names))
    assert.are.same({ xterm = { 7, 814 }, ["a b "] = { 1813 } }, pids)
  end)
  it("is empty without output", function()
    assert.are.same({ "", {} }, { rowsrc.own_procs(nil, function() return true end) })
  end)
end)

describe("rowsrc.kill", function()
  local procs = rowsrc.parse_ps("firefox\nfirefox\nfirewalld\nxfire\nzsh\n")

  it("needs the kill prefix and two characters", function()
    assert.are.same({}, rowsrc.kill(procs, "fire", T, "gil"))
    assert.are.same({}, rowsrc.kill(procs, "killfire", T, "gil"))
    assert.are.same({}, rowsrc.kill(procs, "kill f", T, "gil"))
    assert.are.same({}, rowsrc.kill(procs, "kill", T, "gil"))
  end)

  it("shows no rows without a user (the confirm scopes pkill with -u)", function()
    assert.are.same({}, rowsrc.kill(procs, "kill fire", T, nil))
    assert.are.same({}, rowsrc.kill(procs, "kill fire", T, ""))
  end)

  it("puts prefix matches before the rest and marks every row danger", function()
    local items = rowsrc.kill(procs, "kill  fire", T, "gil")[1].items
    local names = {}
    for _, it in ipairs(items) do
      names[#names + 1] = it.label
      assert.is_true(it.danger)
      assert.are.equal("ask", it.op.kind)
    end
    assert.are.same({ "firefox", "firewalld", "xfire" }, names)
    assert.are.equal("×2", items[1].hint)
    assert.is_nil(items[2].hint)
  end)
end)

describe("rowsrc.confirm", function()
  local function argv(name, user)
    return rowsrc.confirm({ name = name, count = 1 }, T, user or "gil")[1].items[1].op.argv
  end

  it("builds an argv with no shell, -u and a -- before the name", function()
    local row = rowsrc.confirm({ name = "firefox", count = 2 }, T, "gil")[1].items[1]
    assert.are.equal("kill firefox ×2", row.label)
    assert.is_true(row.danger)
    assert.are.same({ "pkill", "-x", "-u", "gil", "--", "firefox" }, row.op.argv)
  end)

  it("escapes ERE metacharacters so the name matches only itself", function()
    assert.are.equal("a\\.b", argv("a.b")[6])
    assert.are.equal("\\(sd-pam\\)", argv("(sd-pam)")[6])
    assert.are.equal("g\\+\\+", argv("g++")[6])
    assert.are.equal("\\.\\*", argv(".*")[6])
    assert.are.equal("\\[x\\]\\{1\\}\\|\\^\\$\\?\\\\", argv("[x]{1}|^$?\\")[6])
  end)

  it("the escaped pattern matches only the literal name under Lua-free ERE semantics", function()
    -- every metacharacter the escape emits is preceded by a backslash
    local pat = argv(".*")[6]
    assert.is_nil(pat:find("^[^\\]"))
  end)

  it("keeps a hostile name as one argv element", function()
    local a = argv("a b; rm -rf ~")
    assert.are.equal(6, #a)
    assert.are.equal("a b; rm -rf ~", a[6])
  end)

  it("words it per skin", function()
    local nahui = skin.strings.nahui
    assert.are.equal("Kill firefox (2 processes)",
      rowsrc.confirm({ name = "firefox", count = 2 }, nahui, "gil")[1].items[1].label)
    assert.are.equal("Kill zsh", rowsrc.confirm({ name = "zsh", count = 1 }, nahui, "gil")[1].items[1].label)
  end)
end)

describe("rowsrc.lua (#270)", function()
  local function row(q) return rowsrc.lua(q, T)[1].items[1] end

  it("runs 'lua <chunk>' as a statement, results not shown unless returned", function()
    assert.are.same({ kind = "lua", chunk = "client.focus:kill()", show = false }, row("lua client.focus:kill()").op)
    assert.are.equal(T.pal_lua, rowsrc.lua("lua x()", T)[1].title)
  end)

  it("wraps '= <expr>' and 'lua =<expr>' in return and shows the result", function()
    assert.are.same({ kind = "lua", chunk = "return client.focus.class", show = true },
      row("= client.focus.class").op)
    assert.are.same({ kind = "lua", chunk = "return 1 + 1", show = true }, row("=1 + 1").op)
    assert.are.same({ kind = "lua", chunk = "return 1, 2", show = true }, row("lua =1, 2").op)
  end)

  it("keeps the chunk's own text, trimming only the ends", function()
    assert.are.equal("a  =  'b '", row("  lua   a  =  'b '  ").op.chunk)
  end)

  it("shows an inert hint for a prefix without a chunk", function()
    for _, q in ipairs{ "lua ", "=", "=  ", "lua =" } do
      local r = row(q)
      assert.is_nil(r.op, q)
      assert.are.equal(T.pal_lua_hint, r.label, q)
    end
  end)

  it("leaves every other query to the fuzzy rows", function()
    for _, q in ipairs{ "", "lua", "luakit", "lu a", "x = 1", "rename lua x" } do
      assert.is_nil(rowsrc.lua(q, T), q)
    end
  end)
end)

describe("rowsrc.ai (#31)", function()
  local function row(q) return rowsrc.ai(q, T)[1].items[1] end

  it("routes 'ask <q>' and 'ai <q>' to one vimado AI row", function()
    for _, q in ipairs{ "ask what is open", "ai what is open", "  ask what is open  " } do
      local g = rowsrc.ai(q, T)
      assert.are.equal(1, #g, q)
      assert.are.equal(T.pal_ai, g[1].title, q)
      assert.are.same({ kind = "ai", text = "what is open" }, g[1].items[1].op, q)
      assert.are.equal(T.pal_ai_ask:format("what is open"), g[1].items[1].label, q)
      assert.is_true(g[1].items[1].ai, q)
    end
  end)

  it("keeps the question's inner text", function()
    assert.are.equal("move  firefox to 2", row("ai   move  firefox to 2").op.text)
  end)

  it("shows an inert hint for a prefix without a question", function()
    for _, q in ipairs{ "ask ", "ai ", " ai   " } do
      local r = row(q)
      assert.is_nil(r.op, q)
      assert.are.equal(T.pal_ai_hint, r.label, q)
      assert.is_true(r.ai, q)
    end
  end)

  it("leaves every other query to the other rows, '/' included (vim's search address)", function()
    for _, q in ipairs{ "", "ask", "ai", "asking x", "aim x", "/move", "/ move", "lua x", "g/a/d", "rename ai x" } do
      assert.is_nil(rowsrc.ai(q, T), q)
    end
  end)
end)

describe("rowsrc.line_move", function()
  it("offers a runnable row for ':m <address>' (#230)", function()
    local g = rowsrc.line_move("m0", 3, 5, T)
    assert.are.same({ kind = "line_move", to = 1 }, g[1].items[1].op)
    assert.are.equal(T.pal_line_move:format(3, 1), g[1].items[1].label)
    assert.are.same({ kind = "line_move", to = 4 }, rowsrc.line_move("m+1", 3, 5, T)[1].items[1].op)
  end)

  it("an address that leaves the line in place gets an inert row", function()
    local row = rowsrc.line_move("m-1", 3, 5, T)[1].items[1]
    assert.is_nil(row.op)
    assert.are.equal(T.pal_line_stays:format(3), row.label)
  end)

  it("nil for other queries or without a line", function()
    assert.is_nil(rowsrc.line_move("mpv", 3, 5, T))
    assert.is_nil(rowsrc.line_move("m0", nil, 0, T))
  end)

  it("hides the window rows in sections, like rename", function()
    local ctx = { windows = { clients = { { name = "m0", class = "m0", tag = 1 } }, tags = {} },
      current_tag = "", current_line = 2, lines = 3 }
    local out = rowsrc.sections(ctx, "m0", T)
    assert.are.equal(1, #out)
    assert.are.same({ kind = "line_move", to = 1 }, out[1].items[1].op)
  end)
end)

describe("rowsrc.rename", function()
  it("offers a runnable row for 'rename <name>'", function()
    local row = rowsrc.rename("rename  web  ", "dev", T)[1].items[1]
    assert.are.same({ kind = "rename", name = "web" }, row.op)
    assert.are.equal("dev", row.hint)
  end)

  it("clears a named line's name on a bare 'rename' (ADR 0015)", function()
    local row = rowsrc.rename("rename", "dev", T)[1].items[1]
    assert.are.same({ kind = "rename", name = "" }, row.op)
    assert.are.equal(T.pal_rename_clear, row.label)
  end)

  it("shows an inert hint for a bare 'rename' on an unnamed line", function()
    local row = rowsrc.rename("rename ", "", T)[1].items[1]
    assert.is_nil(row.op)
    assert.are.equal(T.pal_rename_hint, row.label)
  end)

  it("ignores other queries and needs a focused tag", function()
    assert.are.same({}, rowsrc.rename("renamed", "dev", T))
    assert.are.same({}, rowsrc.rename("rename x", nil, T))
    assert.are.same({}, rowsrc.rename("web", "dev", T))
  end)

  it("cleans the name: control bytes, length, bad utf-8", function()
    assert.are.equal("a b", rowsrc.clean_name("a\nb"))
    assert.is_nil(rowsrc.clean_name("  \t "))
    assert.is_nil(rowsrc.clean_name("\xff\xfe"))
    assert.are.equal(rowsrc.MAX_NAME, utf8.len(rowsrc.clean_name(("é"):rep(100))))
  end)
end)

-- #507: "rename " listed the app "Bulk Rename" first, and Enter launched it
describe("rowsrc.explicit", function()
  it("is true for the commands with a row of their own", function()
    for _, q in ipairs({ "rename x", "rename ", " rename x", "kill ssh", "kill ", "m0", "m$", "move 2", "g/x/d", "v/x/" }) do
      assert.is_true(rowsrc.explicit(q, ""), q)
    end
  end)
  it("leaves searches alone", function()
    for _, q in ipairs({ "", "renamed", "kill", "killer", "m", "mpv", "move", "git", "2 " }) do
      assert.is_false(rowsrc.explicit(q, "dev"), q)
    end
  end)
  it("takes a bare rename only where it clears a name", function()
    assert.is_true(rowsrc.explicit("rename", "dev"))
    assert.is_false(rowsrc.explicit("rename", ""))
    assert.is_false(rowsrc.explicit("rename", nil))
  end)
end)

-- #507: a late ps or app scan re-renders; the selection must stay on its row
describe("rowsrc.find_row", function()
  local function win(ref) return { label = "zsh", glyph = "w", op = { kind = "jump", client = ref } } end
  it("tells two windows of one name apart", function()
    assert.are.equal(2, rowsrc.find_row({ win(1), win(2) }, win(2)))
  end)
  it("prefers the row itself over an equal label", function()
    local a, b = { label = "undo", glyph = ">", hotkey = 1 }, { label = "undo", glyph = ">", mode = "normal" }
    assert.are.equal(2, rowsrc.find_row({ a, b }, b))
  end)
  it("falls back to the label, then nil", function()
    assert.are.equal(1, rowsrc.find_row({ win(1) }, win(9)))
    assert.is_nil(rowsrc.find_row({ win(1) }, { label = "gone", glyph = "w" }))
  end)
end)

describe("rowsrc.sections", function()
  local ctx = { current_tag = "dev", user = "gil", procs = rowsrc.parse_ps("awesome\nrename\n"),
    windows = { clients = { { name = "awesome notes", class = "x", ref = 1 } }, tags = {} } }

  it("a plain query never lists a kill row, even for a process name", function()
    for _, s in ipairs(rowsrc.sections(ctx, "awesome", T)) do
      for _, it in ipairs(s.items) do assert.are_not.equal("ask", it.op and it.op.kind) end
    end
  end)

  it("'kill <name>' lists the kill rows and hides the windows", function()
    local out = rowsrc.sections(ctx, "kill awe", T)
    assert.are.equal(1, #out)
    assert.are.equal("ask", out[1].items[1].op.kind)
  end)

  it("never produces an eval row: every runnable op is a known kind", function()
    local known = { jump = true, view = true, ask = true, kill = true, rename = true }
    for _, q in ipairs({ "rename x", "kill ren", "ren", "1+1", "os.execute('x')" }) do
      for _, s in ipairs(rowsrc.sections(ctx, q, T)) do
        for _, it in ipairs(s.items) do assert.is_true(it.op == nil or known[it.op.kind]) end
      end
    end
  end)
end)

describe("rowsrc.clients (#193)", function()
  local data = { clients = { { name = "one", class = "XTerm", ref = {} } },
    tags = { { name = "term", index = 1, ref = {} } } }

  it("returns the windows section without the tags", function()
    local out = rowsrc.clients(data, "term", T)
    assert.are.equal(1, #out)
    assert.are.equal(T.pal_windows, out[1].title)
  end)

  it("is empty when no client matches, even if a tag does", function()
    assert.are.same({}, rowsrc.clients(data, "nomatch", T))
    assert.are.same({}, rowsrc.clients({ clients = {}, tags = data.tags }, "term", T))
  end)
end)

describe("rowsrc.windows sticky clients (#737)", function()
  local data = { clients = {
    { name = "notes", class = "Gvim", tag = 2, ref = {} },
    { name = "clock", class = "Xclock", tag = 3, sticky = true, ref = {} },
  } }

  it("lists them, marked, without mod+n", function()
    local items = rowsrc.windows(data, "o", T)[1].items
    local by = {}
    for _, it in ipairs(items) do by[it.label] = it end
    assert.are.equal("▪", by.clock.glyph)
    assert.are.equal("sticky · Xclock", by.clock.hint)
    assert.are.same({}, by.clock.keys)
    assert.are.equal("▢", by.notes.glyph)
    assert.are.same({ "mod", "2" }, by.notes.keys)
  end)
end)

describe("rowsrc.insert_windows (#282)", function()
  local a, b, c = {}, {}, {}
  local data = { clients = {
    { name = "term one", class = "XTerm", ref = a },
    { name = "term two", class = "XTerm", ref = b },
    { name = "term cut", class = "XTerm", ref = c, cut = true },
  } }

  it("places instead of jumping, and leaves cut clients out", function()
    local out = rowsrc.insert_windows(data, "term", T)
    assert.are.equal(1, #out)
    assert.are.equal(T.pal_windows, out[1].title)
    assert.are.equal("enter moves · shift+enter copies", out[1].note)
    assert.are.equal(2, #out[1].items)
    assert.are.same({ kind = "place", client = a }, out[1].items[1].op)
    assert.are.equal(b, out[1].items[2].op.client)
  end)

  it("ranks the focused client last", function()
    local items = rowsrc.insert_windows(data, "term", T, a)[1].items
    assert.are.equal(b, items[1].op.client)
    assert.are.equal(a, items[2].op.client)
  end)

  it("shows nothing without a query or a match", function()
    assert.are.same({}, rowsrc.insert_windows(data, "", T))
    assert.are.same({}, rowsrc.insert_windows(data, "nomatch", T))
    assert.are.same({}, rowsrc.insert_windows({ clients = { data.clients[3] } }, "term", T))
  end)
end)

describe("rowsrc.fuzzy (#248)", function()
  it("tiers prefix > word start > substring > scattered", function()
    assert.are.equal(5, (rowsrc.fuzzy("fi", "Firefox")))
    assert.are.equal(4, (rowsrc.fuzzy("ed", "Text Editor")))
    assert.are.equal(3, (rowsrc.fuzzy("ref", "Firefox")))
    assert.are.equal(1, (rowsrc.fuzzy("ffx", "Firefox")))
    assert.is_nil(rowsrc.fuzzy("xf", "Firefox"))
  end)

  it("matches whole codepoints, case-insensitive in ASCII", function()
    assert.are.equal(5, (rowsrc.fuzzy("マン", "マンガ reader")))
    assert.are.equal(1, (rowsrc.fuzzy("まが", "まんが")))
    assert.is_nil(rowsrc.fuzzy("\x81", "まんが"))  -- a lone continuation byte is no codepoint of it
    assert.are.equal(5, (rowsrc.fuzzy("KI", "kitty")))
  end)

  it("ranks a tighter scatter higher within its tier", function()
    local _, tight = rowsrc.fuzzy("ab", "xaxbxxxxxx")
    local _, loose = rowsrc.fuzzy("ab", "xaxxxxxxbx")
    assert.is_true(tight > loose)
  end)

  it("matches everything at tier 0 on an empty query", function()
    assert.are.equal(0, (rowsrc.fuzzy("", "anything")))
    assert.are.equal(0, (rowsrc.fuzzy("  ", "anything")))
  end)
end)

describe("rowsrc.rank (#248)", function()
  local function row(label, hint, search) return { label = label, hint = hint, search = search } end
  local rows = {
    row("Files", "files"),
    row("Firefox", "web", "web Web Browser www"),
    row("GIMP", "graphics", "graphics Image Editor"),
    row("kitty", "shell"),
    row("Nautilus fifo"),
  }
  local function labels(list)
    local out = {}
    for i, r in ipairs(list) do out[i] = r.label end
    return out
  end

  it("orders by tier, then launch count, then input order", function()
    assert.are.same({ "Files", "Firefox", "Nautilus fifo" }, labels(rowsrc.rank(rows, "fi")))
    assert.are.same({ "Firefox", "Files", "Nautilus fifo" },
      labels(rowsrc.rank(rows, "fi", { counts = { Firefox = 2 } })))
  end)

  it("counts never lift a weaker match over a stronger one", function()
    assert.are.same({ "Nautilus fifo", "Firefox" }, labels(rowsrc.rank(rows, "fif", { counts = { Firefox = 9 } })))
  end)

  it("returns each match's tier", function()
    local out, tiers = rowsrc.rank(rows, "fi")
    assert.are.same({ "Files", "Firefox", "Nautilus fifo" }, labels(out))
    assert.are.same({ 5, 5, 4 }, tiers)
    assert.are.same({ 2 }, select(2, rowsrc.rank(rows, "image")))
  end)

  it("takes a row's own count before opts.counts", function()
    local r = { { label = "a1" }, { label = "a2", count = 3 } }
    assert.are.same({ "a2", "a1" }, labels(rowsrc.rank(r, "a", { counts = { a1 = 1 } })))
  end)

  it("finds the search text and hint by substring, below label matches", function()
    assert.are.same({ "GIMP" }, labels(rowsrc.rank(rows, "image")))
    assert.are.same({ "Firefox" }, labels(rowsrc.rank(rows, "www")))
    assert.are.same({ "kitty" }, labels(rowsrc.rank(rows, "shell")))
  end)

  it("lists every row by launch count, then input order, on an empty query", function()
    assert.are.same({ "kitty", "Files", "Firefox", "GIMP", "Nautilus fifo" },
      labels(rowsrc.rank(rows, "", { counts = { kitty = 3 } })))
  end)

  it("keeps input order for equal matches", function()
    local same = { { label = "a", hint = "1" }, { label = "a", hint = "2" }, { label = "a", hint = "3" } }
    local out = rowsrc.rank(same, "a")
    assert.are.same({ "1", "2", "3" }, { out[1].hint, out[2].hint, out[3].hint })
  end)

  it("ranks 30k rows (timing printed, not asserted)", function()
    local big = {}
    for i = 1, 30000 do big[i] = { label = ("Artist %d/Album %d/%02d track name.flac"):format(i % 300, i % 40, i % 20) } end
    local t = os.clock()
    local n1 = #rowsrc.rank(big, "a")
    local n2 = #rowsrc.rank(big, "alb 3")
    print(("\nrowsrc.rank 30k: %.0f ms for two queries (%d, %d matches)"):format((os.clock() - t) * 1000, n1, n2))
  end)
end)

describe("rowsrc.split_apps (#248 review)", function()
  local rows = {
    { label = "Terminal", pinned = true },
    { label = "Control Center", count = 9 },
    { label = "Lockbox", count = 1 },
    { label = "Files" },
  }
  local function labels(list)
    local out = {}
    for i, r in ipairs(list) do out[i] = r.label end
    return out
  end

  it("shows the pinned rows, then the most launched, before a query", function()
    local items, loose = rowsrc.split_apps(rows, " ", true, 2)
    assert.are.same({ "Terminal", "Control Center", "Lockbox" }, labels(items))
    assert.are.same({}, loose)
  end)

  it("keeps scattered app matches below matching commands", function()
    local items, loose = rowsrc.split_apps(rows, "ctl", true, 7)
    assert.are.same({}, items)
    assert.are.same({ "Control Center" }, labels(loose))
  end)

  it("keeps them in place when no command matches", function()
    local items, loose = rowsrc.split_apps(rows, "ctl", false, 7)
    assert.are.same({ "Control Center" }, labels(items))
    assert.are.same({}, loose)
  end)

  it("leaves real matches above the commands", function()
    local items = rowsrc.split_apps(rows, "lock", true, 7)
    assert.are.same({ "Lockbox" }, labels(items))
  end)
end)

describe("rowsrc.extends (#248)", function()
  it("is true when the new query only adds to the old one", function()
    assert.is_true(rowsrc.extends("fi", "fir"))
    assert.is_true(rowsrc.extends(" fi", "fir "))
    assert.is_false(rowsrc.extends("fir", "fi"))
    assert.is_false(rowsrc.extends("fi", "fx"))
    assert.is_false(rowsrc.extends(nil, "f"))
    assert.is_false(rowsrc.extends("", "f"))
  end)
end)

describe("rowsrc.rank_from (#580)", function()
  local function pool(n)
    local words = { "Firefox", "Files", "Terminal", "Calculator", "Settings", "Control Center", "Bulk Rename", "まんが" }
    local t = {}
    for i = 1, n do
      local a, b = words[(i * 7) % #words + 1], words[(i * 3) % #words + 1]
      t[i] = { label = a .. " " .. b .. " " .. i, hint = "Utility", search = "tools " .. b, count = i % 4 }
    end
    return t
  end

  it("equals a full rank for every query typed one key at a time, fuzzy tier included", function()
    local rows = pool(300)
    local opts = { counts = {} }
    for _, typed in ipairs({ "firefox", "ctl", "ftr", "bulk r", "tools", "まん", " fi", "zzz" }) do
      local prev
      for n = 1, #typed do
        local q = typed:sub(1, n)
        local hits, tiers
        hits, tiers, prev = rowsrc.rank_from(prev, rows, q, opts)
        local want, wtiers = rowsrc.rank(rows, q, opts)
        assert.are.same(want, hits, q)
        assert.are.same(wtiers, tiers, q)
      end
    end
  end)

  it("ranks only the previous hits when the query extends", function()
    local rows = pool(300)
    local _, _, prev = rowsrc.rank_from(nil, rows, "fi")
    local prev_n = #prev.hits
    local hits, _, p2 = rowsrc.rank_from(prev, rows, "fir")
    assert.is_true(#hits < prev_n)
    assert.are.same(rowsrc.rank(rows, "fir"), hits)
    assert.are.equal(hits, p2.hits)
  end)

  it("starts over when the query shrinks, changes or the rows are another list", function()
    local rows = pool(50)
    local _, _, prev = rowsrc.rank_from(nil, rows, "fir")
    assert.are.same(rowsrc.rank(rows, "fi"), (rowsrc.rank_from(prev, rows, "fi")))
    assert.are.same(rowsrc.rank(rows, "ter"), (rowsrc.rank_from(prev, rows, "ter")))
    local other = pool(20)
    assert.are.same(rowsrc.rank(other, "fire"), (rowsrc.rank_from(prev, other, "fire")))
  end)

  it("ranks a 30k list's second key from the first key's hits only", function()
    -- spies on the pool rank_from hands to rank: work done, not wall-clock time (#693).
    -- Row reads can't be counted: rank caches each row's lowered text.
    local rows = pool(30000)
    local rank, pools = rowsrc.rank, {}
    rowsrc.rank = function(p, ...)
      pools[#pools + 1] = #p
      return rank(p, ...)
    end
    local ok, err = pcall(function()
      local _, _, prev = rowsrc.rank_from(nil, rows, "f")
      local hits = rowsrc.rank_from(prev, rows, "fi")
      assert.are.same(rank(rows, "fi"), hits)
      assert.are.same({ #rows, #prev.hits }, pools, "pool sizes of the first and second key")
      assert.is_true(#prev.hits < #rows / 2)
    end)
    rowsrc.rank = rank
    assert(ok, err)
  end)
end)

describe("rowsrc.split_apps with a previous rank (#580)", function()
  it("gives the same items and loose rows as a fresh call, key by key", function()
    local rows = {}
    for i = 1, 200 do rows[i] = { label = ({ "Control Center", "Firefox", "Files", "Lockbox", "Bulk Rename" })[i % 5 + 1] .. " " .. i, count = i % 3 } end
    for _, commands in ipairs({ true, false }) do
      local prev
      for _, q in ipairs({ "c", "ct", "ctl", "ctl c", "f", "fi" }) do
        local items, loose
        items, loose, prev = rowsrc.split_apps(rows, q, commands, 7, prev)
        local wi, wl = rowsrc.split_apps(rows, q, commands, 7)
        assert.are.same(wi, items, q)
        assert.are.same(wl, loose, q)
      end
    end
  end)
end)

describe("rowsrc.global (:g, #231)", function()
  local doc = {
    { words = { { class = "kitty", name = "vim" } } },
    { words = { { class = "firefox", name = "mail" } } },
    { words = { { class = "kitty", name = "htop" } } },
  }
  it("runs the command over the matched lines", function()
    local g = rowsrc.global("g/kitty/d", doc, T)
    assert.are.same({ kind = "global", cmd = "d", lines = { 1, 3 } }, g[1].items[1].op)
    assert.are.equal(T.pal_global_d:format("1, 3"), g[1].items[1].label)
    assert.are.same({ kind = "global", cmd = "y", register = "a", lines = { 2 } },
      rowsrc.global("v/kitty/y a", doc, T)[1].items[1].op)
  end)
  it("shows an inert row without a command, for a bad one, without a match", function()
    assert.are.equal(T.pal_global_hint:format(2), rowsrc.global("g/kitty", doc, T)[1].items[1].label)
    assert.is_nil(rowsrc.global("g/kitty", doc, T)[1].items[1].op)
    assert.are.equal(T.pal_global_bad:format("s"), rowsrc.global("g/kitty/s", doc, T)[1].items[1].label)
    assert.are.equal(T.pal_global_none, rowsrc.global("g/zzz/d", doc, T)[1].items[1].label)
    assert.is_nil(rowsrc.global("g/zzz/d", doc, T)[1].items[1].op)
  end)
  it("closes one client at once, asks first for more (#595)", function()
    local one = rowsrc.global("g/firefox/close", doc, T)[1].items[1]
    assert.are.same({ kind = "global", cmd = "close", lines = { 2 } }, one.op)
    assert.are.equal(T.pal_global_close:format("2"), one.label)
    assert.is_true(one.danger)
    local many = rowsrc.global("g/kitty/close", doc, T)[1].items[1]
    assert.are.same({ kind = "ask", count = 2, global = { kind = "global", cmd = "close", lines = { 1, 3 } } },
      many.op)
    assert.is_true(many.danger)
    -- the confirmation's one row runs the close itself
    local row = rowsrc.confirm(many.op, T)[1].items[1]
    assert.are.equal(T.close_ask:format(2), row.label)
    assert.are.same(many.op.global, row.op)
    assert.is_true(row.danger)
  end)
  it("counts the clients g/pat/close takes: shown ones, each once (#595)", function()
    local a, b = { id = 1 }, { id = 2 }
    local lines_ = { { words = { a, b } }, { words = { b, { id = 3, hidden = true }, { id = 4, sticky = true } } } }
    assert.are.equal(2, rowsrc.close_count(lines_, { 1, 2 }))
    assert.are.equal(1, rowsrc.close_count(lines_, { 2 }))
    assert.are.equal(0, rowsrc.close_count(lines_, {}))
  end)
  it("lists at most 8 line numbers", function()
    local many = {}
    for i = 1, 10 do many[i] = { words = { { class = "kitty" } } } end
    assert.are.equal(T.pal_global_fold:format("1, 2, 3, 4, 5, 6, 7, 8, … (10)"),
      rowsrc.global("g/kitty/fold", many, T)[1].items[1].label)
  end)
  it("is nil for other queries and hides the window rows in sections", function()
    assert.is_nil(rowsrc.global("gimp", doc, T))
    local ctx = { windows = { clients = { { name = "g", class = "g" } }, tags = {} }, doc_lines = doc }
    local out = rowsrc.sections(ctx, "g/kitty/d", T)
    assert.are.equal(1, #out)
    assert.are.equal("global", out[1].items[1].op.kind)
  end)
end)

describe("rowsrc.help", function()
  local docs = {
    { name = "readme", file = "README.md", label = "README", path = "/r/README.md" },
    { name = "customizing", file = "docs/CUSTOMIZING.md", label = "CUSTOMIZING", path = "/r/docs/CUSTOMIZING.md" },
    { name = "mcp", file = "docs/mcp.md", label = "mcp", path = "/r/docs/mcp.md" },
  }
  local function items(q, read) return (rowsrc.help(q, docs, T, read)[1] or { items = {} }).items end

  it("is silent for anything but a help query", function()
    assert.are.same({}, rowsrc.help("helpful", docs, T))
    assert.are.same({}, rowsrc.help("", docs, T))
  end)

  it("lists every doc on a bare 'help'", function()
    local rows = items("help")
    assert.are.equal(3, #rows)
    assert.are.same({ kind = "help", path = "/r/README.md" }, rows[1].op)
  end)

  it("narrows by name prefix and says so when nothing matches", function()
    assert.are.equal(1, #items("help cus"))
    local none = items("help zzz")
    assert.are.equal(1, #none)
    assert.is_nil(none[1].op)
  end)

  it("opens at a heading when the section matches one", function()
    local row = items("help customizing scratch", function() return "# A\n## Scratchpads\n" end)[1]
    assert.are.same({ kind = "help", path = "/r/docs/CUSTOMIZING.md", heading = "Scratchpads" }, row.op)
    local plain = items("help customizing nope", function() return "# A\n" end)[1]
    assert.is_nil(plain.op.heading)
  end)

  it("is an explicit command: it hides the windows", function()
    assert.is_true(rowsrc.explicit("help mcp", ""))
    assert.is_false(rowsrc.explicit("help", ""))
    local ctx = { windows = { clients = { { name = "help mcp", class = "x", tag = 1 } }, tags = {} }, docs = docs }
    local out = rowsrc.sections(ctx, "help mcp", T)
    assert.are.equal(1, #out)
    assert.are.equal("help", out[1].items[1].op.kind)
  end)

  describe("help adr (#821)", function()
    local adrs = {
      { n = 12, num = "0012", file = "0012-the-desktop-as-a-vim-document.md",
        slug = "the-desktop-as-a-vim-document", title = "The desktop as a vim document", status = "accepted" },
      { n = 1, num = "0001", file = "0001-keep-fennel-and-lua.md",
        slug = "keep-fennel-and-lua", title = "Keep Fennel and Lua side by side; Lua is primary" },
    }
    local function adr_items(q, list) return (rowsrc.help(q, {}, T, nil, list)[1] or { items = {} }).items end

    it("lists every ADR with number, title and status", function()
      local rows = adr_items("help adr", adrs)
      assert.are.equal(2, #rows)
      assert.are.equal("open ADR 0012 — The desktop as a vim document (accepted)", rows[1].label)
      assert.are.same({ kind = "adr", file = "0012-the-desktop-as-a-vim-document.md", num = "0012" }, rows[1].op)
      assert.are.equal("open ADR 0001 — Keep Fennel and Lua side by side; Lua is primary", rows[2].label)
    end)

    it("matches by number or title words", function()
      assert.are.equal(1, #adr_items("help adr 12", adrs))
      assert.are.equal("0012", adr_items("help adr 0012", adrs)[1].op.num)
      assert.are.equal(1, #adr_items("help adr fennel lua", adrs))
    end)

    it("has no rows without a list (no git, no repo, no branch)", function()
      assert.are.same({}, rowsrc.help("help adr", {}, T, nil, nil))
      assert.are.same({}, rowsrc.help("help adr 12", {}, T, nil, {}))
    end)

    it("says so when a list has no match", function()
      local none = adr_items("help adr 99", adrs)
      assert.are.equal(1, #none)
      assert.is_nil(none[1].op)
      assert.matches("adr 99", none[1].label)
    end)
  end)
end)

describe("rowsrc.registers (#596)", function()
  local registers = require("vimado.registers")
  local clients = { [1] = { class = "firefox", name = "docs" }, [2] = { class = "kitty", name = "" },
    [3] = { class = "mpv", name = "film" } }
  local function store()
    local r = registers.new()
    r:store({ op = "cut", ids = { 1, 2 }, linewise = true }, "a")
    r:store({ op = "yank", ids = { 3 } })
    return r:list()
  end

  it("parses reg and registers, with or without names", function()
    assert.are.equal("", rowsrc.parse_registers("reg"))
    assert.are.equal("", rowsrc.parse_registers(" registers "))
    assert.are.equal('a1"', rowsrc.parse_registers('reg A 1"'))
    assert.is_nil(rowsrc.parse_registers("regex"))
    assert.is_nil(rowsrc.parse_registers("firefox"))
  end)

  it("is nil for any other query", function()
    assert.is_nil(rowsrc.registers("fire", store(), clients, T))
  end)

  it("lists every register holding clients; Enter puts it", function()
    local sec = rowsrc.registers("reg", store(), clients, T)[1]
    assert.are.equal(T.pal_registers, sec.title)
    assert.are.equal(T.pal_note_put, sec.note)
    local glyphs, labels, ops = {}, {}, {}
    for i, it in ipairs(sec.items) do glyphs[i], labels[i], ops[i] = it.glyph, it.label, it.op end
    assert.are.same({ '"', '"', '"' }, glyphs) -- one char: nahui's glyph slot is narrow
    assert.are.same({ '"  ▷ film', "0  ▷ film", "a  ◇ docs · ◐ kitty" }, labels)
    assert.are.same({ kind = "put", register = "a" }, ops[3])
    assert.are.equal('"', ops[1].register)
    assert.are.equal(T.pal_reg_cut:format(2) .. " · " .. T.pal_reg_lines, sec.items[3].hint)
    assert.are.equal(T.pal_reg_copied:format(1), sec.items[1].hint)
  end)

  it("reg a filters to the named registers, case-blind", function()
    local sec = rowsrc.registers("reg A", store(), clients, T)[1]
    assert.are.equal(1, #sec.items)
    assert.are.equal("a", sec.items[1].op.register)
  end)

  it("shows an inert row when no register matches", function()
    local sec = rowsrc.registers("reg z", store(), clients, T)[1]
    assert.are.equal(T.pal_reg_none, sec.items[1].label)
    assert.is_nil(sec.items[1].op)
    assert.are.equal(T.pal_reg_none, rowsrc.registers("reg", {}, {}, T)[1].items[1].label)
  end)

  it("is an explicit command and takes the dynamic sections over", function()
    assert.is_true(rowsrc.explicit("reg a"))
    assert.is_true(rowsrc.explicit("reg"))
    assert.is_true(rowsrc.explicit("registers"))
    assert.is_false(rowsrc.explicit("regex"))
    local out = rowsrc.sections({ registers = store(), reg_clients = clients,
      windows = { clients = { { name = "reg editor", class = "x", ref = "c" } } } }, "reg", T)
    assert.are.equal(1, #out)
    assert.are.equal(T.pal_registers, out[1].title)
  end)
end)

describe("rowsrc.delmarks (#807)", function()
  local set = { { letter = "a", line = 3, label = "kitty" }, { letter = "b", line = 1, label = "firefox" } }

  it("is nil for any other query", function()
    assert.is_nil(rowsrc.delmarks("fire", set, T))
    assert.is_nil(rowsrc.delmarks("m a", set, T))
  end)

  it("deletes the typed set, mixed and ranged", function()
    local sec = rowsrc.delmarks("delm a-d", set, T)[1]
    assert.are.equal(T.pal_marks, sec.title)
    assert.are.equal(T.pal_note_delm, sec.note)
    assert.are.equal(T.pal_delm:format("abcd"), sec.items[1].label)
    assert.are.same({ "a", "b", "c", "d" }, sec.items[1].op.letters)
    assert.are.same({ "a", "b", "c" }, rowsrc.delmarks("delm abc", set, T)[1].items[1].op.letters)
  end)

  it("delm! clears them all", function()
    local it = rowsrc.delmarks("delm!", set, T)[1].items[1]
    assert.are.equal(T.pal_delm_all, it.label)
    assert.is_true(it.op.all)
  end)

  it("a bare delm lists the set letters (the map to pick from)", function()
    local sec = rowsrc.delmarks("delm", set, T)[1]
    assert.are.equal(2, #sec.items)
    assert.are.equal(T.pal_delm:format("a"), sec.items[1].label)
    assert.are.equal(T.pal_line_hint:format(3), sec.items[1].hint)
    assert.are.same({ "b" }, sec.items[2].op.letters)
    assert.are.equal(T.pal_delm_none, rowsrc.delmarks("delm", {}, T)[1].items[1].label)
  end)

  it("is an explicit command and takes the dynamic sections over", function()
    assert.is_true(rowsrc.explicit("delm a"))
    assert.is_true(rowsrc.explicit("delmarks!"))
    assert.is_false(rowsrc.explicit("delmer a"))
    local out = rowsrc.sections({ mark_rows = set,
      windows = { clients = { { name = "delm notes", class = "x", ref = "c" } } } }, "delm a", T)
    assert.are.equal(1, #out)
    assert.are.equal(T.pal_marks, out[1].title)
  end)
end)

describe("rowsrc.windows with a terminal's program (#710)", function()
  local rowsrc = require("vimado.rowsrc")
  local T = { pal_windows = "windows", pal_note_jump = "jump", pal_tags = "lines", pal_line_hint = "line %d" }
  it("shows the terminal's label and matches its program as the class", function()
    local data = { clients = {
      { name = "me@box: ~/dev", class = "kitty", label = "~/dev", ref = 1 },
      { name = "me@box: sudo htop", class = "kitty", app = "htop", label = "htop", ref = 2 },
    } }
    local sec = rowsrc.windows(data, "htop", T)[1]
    assert.are.equal(1, #sec.items)
    assert.are.equal("htop", sec.items[1].label)
    assert.are.equal("kitty", sec.items[1].hint)
    assert.are.equal(3, rowsrc.score("htop", "kitty", "sudo htop", "htop"))
    assert.are.equal(2, rowsrc.score("ssh", "kitty", "x", "ssh garden"))
    sec = rowsrc.windows(data, "kitty", T)[1]
    assert.are.equal("~/dev", sec.items[2].label) -- sorted by the label shown
  end)
end)

describe("nahui's row pictograms", function()
  local lineicons = require("vimado.lineicons")
  local function icons(secs)
    assert.is_true(#secs > 0)
    for _, sec in ipairs(secs) do
      for _, it in ipairs(sec.items) do
        assert.is_string(it.icon, it.label)
        assert.is_true(#lineicons.ops(it.icon) > 0)
      end
    end
  end
  it("every dynamic row names one beside manga's glyph", function()
    local data = { clients = { { name = "notes", class = "kitty", tag = 1, ref = "a" },
      { name = "pinned", class = "mpv", tag = 1, ref = "b", sticky = true } }, tags = { { index = 1, name = "n", ref = "t" } } }
    icons(rowsrc.windows(data, "n", T))
    icons(rowsrc.insert_windows(data, "n", T))
    icons(rowsrc.kill({ { name = "sleep", count = 1 } }, "kill sl", T, "me"))
    icons(rowsrc.lua("= 1", T))
    icons(rowsrc.rename("rename x", "", T))
    icons(rowsrc.registers("reg", {}, {}, T))
    icons(rowsrc.delmarks("delm!", {}, T))
    icons(rowsrc.help("help", { { label = "README", file = "README.md", path = "/x", name = "readme" } }, T))
  end)
  it("naming an unnamed line has no empty hint", function()
    assert.is_nil(rowsrc.rename("rename x", "", T)[1].items[1].hint)
  end)
end)

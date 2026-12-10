local lines = require("vimado.lines")

describe("lines.rule_match", function()
  local rules = {
    { class = "firefox", line = "web" },
    { class = { "kitty", "Alacritty" }, line = "dev" },
    { instance = "jupyter", line = "ml" },
    { class = "Chromium", role = "browser", line = "web2" },
    { class = "Chromium", line = "misc" },
  }

  it("matches a class ignoring case", function()
    local r, i = lines.rule_match(rules, { class = "Firefox" })
    assert.are.equal("web", r.line)
    assert.are.equal(1, i)
  end)

  it("matches any class of a list", function()
    assert.are.equal("dev", lines.rule_match(rules, { class = "alacritty" }).line)
    assert.are.equal("dev", lines.rule_match(rules, { class = "kitty" }).line)
  end)

  it("matches the instance", function()
    assert.are.equal("ml", lines.rule_match(rules, { class = "Firefox-x", instance = "Jupyter" }).line)
  end)

  it("needs every field a rule sets; role is case-sensitive", function()
    assert.are.equal("web2", lines.rule_match(rules, { class = "chromium", role = "browser" }).line)
    assert.are.equal("misc", lines.rule_match(rules, { class = "chromium", role = "Browser" }).line)
    assert.are.equal("misc", lines.rule_match(rules, { class = "chromium" }).line)
  end)

  it("the first match wins", function()
    local r = lines.rule_match({ { class = "xterm", line = "a" }, { class = "xterm", line = "b" } },
      { class = "XTerm" })
    assert.are.equal("a", r.line)
  end)

  it("nothing matches: nil", function()
    assert.is_nil(lines.rule_match(rules, { class = "gimp" }))
    assert.is_nil(lines.rule_match(rules, {}))
    assert.is_nil(lines.rule_match(nil, { class = "firefox" }))
    assert.is_nil(lines.rule_match({}, { class = "firefox" }))
  end)
end)

describe("lines.rule_place", function()
  local rules = {
    { class = "kitty", line = "dev" },
    { class = "jupyter", line = "ml" },
    { class = "firefox", line = "web" },
    { class = "xterm", line = "dev" },
  }

  it("an existing named line is used", function()
    assert.are.same({ line = 2, insert = false }, lines.rule_place({ false, "ml", "web" }, rules, "ml"))
  end)

  it("a missing line goes after the last one an earlier rule names", function()
    assert.are.same({ line = 2, insert = true }, lines.rule_place({ "dev", false, "web" }, rules, "ml"))
    assert.are.same({ line = 3, insert = true }, lines.rule_place({ "dev", "ml", false }, rules, "web"))
  end)

  it("else before the first one a later rule names", function()
    assert.are.same({ line = 2, insert = true }, lines.rule_place({ "x", "web", "ml" }, rules, "dev"))
  end)

  it("unnamed and unruled lines don't order it", function()
    assert.are.same({ line = 4, insert = true }, lines.rule_place({ "x", false, "y" }, rules, "dev"))
  end)

  it("one screen line: at the end", function()
    assert.are.same({ line = 2, insert = true }, lines.rule_place({ false }, rules, "web"))
  end)

  it("a line's rank is its first rule's", function()
    -- dev ranks 1 although rule 4 names it too
    assert.are.same({ line = 1, insert = true }, lines.rule_place({ "ml" }, rules, "dev"))
  end)

  it("the first of two same-named lines is used", function()
    assert.are.same({ line = 1, insert = false }, lines.rule_place({ "web", "web" }, rules, "web"))
  end)
end)

describe("lines.check_rules", function()
  local check = lines.check_rules

  it("accepts a valid list", function()
    assert.is_nil(check({}))
    assert.is_nil(check({
      { class = "firefox", line = "web" },
      { class = { "kitty", "Alacritty" }, instance = "dev", role = "x", line = "dev", pinned = true, follow = false },
    }))
  end)

  it("refuses a map", function()
    assert.matches("must be a list", check({ web = { class = "firefox", line = "web" } }), 1, true)
  end)

  it("refuses a rule that isn't a table", function()
    assert.matches("'line_rules[1]' must be a table", check({ "firefox" }), 1, true)
  end)

  it("refuses unknown fields", function()
    assert.matches("unknown field 'tag'", check({ { class = "a", line = "b", tag = 2 } }), 1, true)
  end)

  it("refuses bad matchers", function()
    assert.matches("class' must be a string or a list", check({ { class = 3, line = "b" } }), 1, true)
    assert.matches("class' must be a string or a list", check({ { class = {}, line = "b" } }), 1, true)
    assert.matches("role' must be a string or a list", check({ { role = { 1 }, line = "b" } }), 1, true)
    assert.matches("instance' must be a string or a list", check({ { instance = "", line = "b" } }), 1, true)
  end)

  it("needs a line name and a matcher", function()
    assert.matches("line' must name a line", check({ { class = "a" } }), 1, true)
    assert.matches("line' must name a line", check({ { class = "a", line = " " } }), 1, true)
    assert.matches("needs a class, instance or role", check({ { line = "web" } }), 1, true)
  end)

  it("checks the flags", function()
    assert.matches("pinned' must be a boolean", check({ { class = "a", line = "b", pinned = 1 } }), 1, true)
    assert.matches("'line_rules[2].follow' must be a boolean", check({ { class = "a", line = "b" }, { class = "a", line = "b", follow = "y" } }), 1, true)
  end)
end)

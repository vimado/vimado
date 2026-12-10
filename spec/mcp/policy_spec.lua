local policy = require("vimado.mcp.policy")

describe("mcp.policy", function()
  it("puts every tool in exactly one tier", function()
    local seen = {}
    for tier, names in pairs(policy.TIERS) do
      for _, n in ipairs(names) do
        assert.is_nil(seen[n], n .. " in two tiers")
        seen[n] = tier
        assert.are.equal(tier, policy.tier_of(n))
      end
    end
  end)

  -- "keys" guards against a tool that rebinds or sends keys. Reading the
  -- keymap is fine; send_keys (#91) runs bindings' callbacks, never X input,
  -- refuses launchers, media and quit (keymap.send_refusal), and is dev only
  local KEYS_OK = { list_keys = true, send_keys = true }
  it("shows pixels outside screenshot only where screenshot is granted", function()
    assert.is_true(policy.shows_pixels({ allow = { "read", "dev", "screen" } }))
    assert.is_true(policy.shows_pixels({ allow = { "dev", "screenshot" } }))
    assert.is_false(policy.shows_pixels({ allow = { "read", "act", "dev" } }))
    assert.is_false(policy.shows_pixels(false))
  end)

  it("keeps send_keys in the dev tier", function()
    assert.are.equal("dev", policy.tier_of("send_keys"))
  end)
  it("never lists an eval-like tool", function()
    for _, names in pairs(policy.TIERS) do
      for _, n in ipairs(names) do
        assert.is_falsy(n:match("eval") or n:match("lua") or n:match("beautiful")
          or (n:match("keys") and not KEYS_OK[n]), n)
      end
    end
  end)

  it("defaults to read + act", function()
    assert.are.same({ "read", "act" }, policy.DEFAULT_ALLOW)
    local set = policy.allowed_set(policy.DEFAULT_ALLOW)
    assert.is_true(set.list_windows)
    assert.is_true(set.focus_window)
    assert.is_nil(set.screenshot)
    assert.is_nil(set.spawn)
    assert.is_nil(set.kill_window)
    assert.is_nil(set.list_notifications)
  end)

  it("serves notification content only on an explicit grant", function()
    assert.is_nil(policy.allowed_set{ "read" }.list_notifications)
    assert.is_true(policy.allowed_set{ "private" }.list_notifications)
    assert.is_true(policy.allowed_set{ "list_notifications" }.list_notifications)
  end)

  it("reveals read tools' private fields only with the private tier itself", function()
    assert.is_false(policy.reveals_private({ allow = { "read", "act" } }))
    assert.is_false(policy.reveals_private({ allow = { "read", "list_notifications" } }))
    assert.is_true(policy.reveals_private({ allow = { "read", "private" } }))
    assert.is_false(policy.reveals_private(nil))
    assert.is_false(policy.reveals_private(false))
  end)

  it("expands tiers and single tool names", function()
    local set = policy.allowed_set{ "read", "spawn" }
    assert.is_true(set.vimado_state)
    assert.is_true(set.spawn)
    assert.is_nil(set.kill_window)
  end)

  it("serves the dev tier only in a nested session", function()
    local set, dropped = policy.allowed_set{ "read", "dev" }
    assert.is_true(set.vimado_log)
    assert.is_nil(set.set_screen_size)
    assert.are.same({ "fake_screen", "screenshot_diff", "send_keys", "set_screen_size", "spawn_test_client", "vimado_restart" }, dropped)
    set, dropped = policy.allowed_set({ "set_screen_size" }, { nested = true })
    assert.is_true(set.set_screen_size)
    assert.are.same({}, dropped)
    assert.is_falsy(policy.allowed_set(policy.DEFAULT_ALLOW, { nested = true }).set_screen_size)
  end)

  describe("validate", function()
    it("accepts the defaults and a mixed list", function()
      assert.is_nil(policy.validate{})
      assert.is_nil(policy.validate{ allow = { "read", "screen", "kill_window" } })
      assert.is_nil(policy.validate{ allow = {} })
    end)

    it("fails fast on unknown keys, names and types", function()
      assert.are.equal("unknown key 'mcp.socket'", policy.validate{ socket = "/tmp/x" })
      assert.are.equal("'mcp.allow' must be a list of strings", policy.validate{ allow = "read" })
      assert.are.equal("'mcp.allow' must be a list of strings", policy.validate{ allow = { read = true } })
      assert.matches("^'mcp.allow%[2%]' 'eval' is not a tier %(read, act, private, screen, danger, dev%) or a tool",
        policy.validate{ allow = { "read", "eval" } })
    end)
  end)
end)

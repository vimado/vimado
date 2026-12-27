local adr = require("vimado.adr")

describe("adr", function()
  describe("names", function()
    it("reads git ls-tree names into numbered records", function()
      local adrs = adr.names("0012-the-desktop-as-a-vim-document.md\n0031-tui-first.md\nREADME.md\n")
      assert.are.equal(2, #adrs)
      assert.are.same({ n = 12, num = "0012", slug = "the-desktop-as-a-vim-document",
        file = "0012-the-desktop-as-a-vim-document.md", title = "the desktop as a vim document" }, adrs[1])
      assert.are.equal(31, adrs[2].n)
    end)
  end)

  describe("annotate", function()
    it("takes the status from the front matter and the title from the heading", function()
      local adrs = adr.names("0012-the-desktop-as-a-vim-document.md\n0001-keep-fennel-and-lua.md\n")
      adr.annotate(adrs, table.concat({
        "refs/remotes/origin/docs/adr:0012-the-desktop-as-a-vim-document.md:2:status: accepted",
        "refs/remotes/origin/docs/adr:0012-the-desktop-as-a-vim-document.md:6:# 12. The desktop as a vim document",
        "refs/remotes/origin/docs/adr:0001-keep-fennel-and-lua.md:6:# 1. Keep Fennel and Lua side by side; Lua is primary",
      }, "\n"), "refs/remotes/origin/docs/adr")
      assert.are.equal("accepted", adrs[1].status)
      assert.are.equal("The desktop as a vim document", adrs[1].title)
      assert.is_nil(adrs[2].status)
      assert.are.equal("Keep Fennel and Lua side by side; Lua is primary", adrs[2].title)
    end)

    it("keeps the first line of each kind, so body comments never become the title", function()
      local adrs = adr.names("0012-x.md\n")
      adr.annotate(adrs, table.concat({
        "r:0012-x.md:1:# 12. The real title",
        "r:0012-x.md:9:## A section",
        "r:0012-x.md:20:# a config comment",
      }, "\n"), "r")
      assert.are.equal("The real title", adrs[1].title)
    end)

    it("ignores lines from another ref or files it doesn't know", function()
      local adrs = adr.names("0012-x.md\n")
      adr.annotate(adrs, "refs/remotes/origin/docs/adr:0012-x.md:2:status: accepted\nnope:0012-x.md:3:status: no\n",
        "refs/heads/docs/adr")
      assert.is_nil(adrs[1].status)
    end)
  end)

  describe("match", function()
    local adrs = {
      { n = 12, num = "0012", title = "The desktop as a vim document", status = "accepted" },
      { n = 1, num = "0001", title = "Keep Fennel and Lua side by side; Lua is primary", status = "superseded" },
      { n = 31, num = "0031", title = "TUI first" },
    }
    it("is every ADR with no words", function()
      assert.are.equal(3, #adr.match(adrs, ""))
    end)
    it("is the number alone for a number, padded or not", function()
      assert.are.same({ adrs[1] }, adr.match(adrs, "12"))
      assert.are.same({ adrs[1] }, adr.match(adrs, "0012"))
      assert.are.equal(0, #adr.match(adrs, "99"))
    end)
    it("is every title holding all the words, case-insensitive", function()
      assert.are.same({ adrs[2] }, adr.match(adrs, "fennel lua"))
      assert.are.same({ adrs[1] }, adr.match(adrs, "Desktop VIM"))
      assert.are.equal(0, #adr.match(adrs, "tui desktop"))
    end)
  end)

  describe("body", function()
    it("drops a leading front matter block", function()
      assert.are.equal("# 12. X\n\n## Status\n",
        adr.body("---\nstatus: accepted\n---\n# 12. X\n\n## Status\n"))
    end)
    it("keeps text with no front matter", function()
      assert.are.equal("# 12. X\n", adr.body("# 12. X\n"))
    end)
    it("keeps an unclosed front matter block", function()
      assert.are.equal("---\nstatus: accepted\n", adr.body("---\nstatus: accepted\n"))
    end)
  end)
end)

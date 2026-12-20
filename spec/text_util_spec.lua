-- Tests for sentence extraction / spacing. Stubs KOReader's "util".
package.path = "./?.lua;./?/init.lua;" .. package.path
package.loaded["util"] = {
  -- UTF-8 aware split that works on any Lua (no utf8 library needed)
  splitToChars = function(s)
    local t = {}
    for c in (s or ""):gmatch("[\1-\127\194-\244][\128-\191]*") do t[#t + 1] = c end
    return t
  end,
}
local tu = require("text_util")

describe("text_util.core_sentence", function()
  it("restores the space after a comma before the word", function()
    local s = tu.core_sentence("Extreme positions in sociology,", " to which", "according")
    assert.are.equal("Extreme positions in sociology, <b>according</b> to which", s)
  end)

  it("restores the space at a letter boundary", function()
    local s = tu.core_sentence("opposite position of", "collectivism.", "methodological")
    assert.are.equal("opposite position of <b>methodological</b> collectivism.", s)
  end)

  it("keeps a comma attached to the word (no space before it)", function()
    local s = tu.core_sentence("I like", ", and more.", "reading")
    assert.are.equal("I like <b>reading</b>, and more.", s)
  end)
end)

describe("text_util.html_to_text", function()
  it("strips tags", function()
    assert.are.equal("hello world", tu.html_to_text("<b>hello</b> world"))
  end)
end)

describe("text_util.clean_tag", function()
  it("turns spaces into underscores (AnkiConnect splits tags at spaces)", function()
    assert.are.equal("hard_word", tu.clean_tag("hard word"))
  end)

  it("trims and collapses whitespace", function()
    assert.are.equal("a_b", tu.clean_tag("  a \t\n b  "))
  end)

  it("keeps the :: tag hierarchy", function()
    assert.are.equal("grammar::verbs", tu.clean_tag("grammar::verbs"))
  end)

  it("treats the ideographic space as a separator", function()
    assert.are.equal("東京_物語", tu.clean_tag("東京　物語"))
  end)
end)

describe("text_util.book_tag", function()
  it("builds book::<title>", function()
    assert.are.equal("book::Der_Prozess", tu.book_tag("Der Prozess"))
  end)

  it("drops the subtitle after the first ': '", function()
    assert.are.equal("book::Broken_Money",
      tu.book_tag("Broken Money: Warum unser Finanzsystem uns im Stich lässt"))
    assert.are.equal("book::Das_Kapital",
      tu.book_tag("Das Kapital: Alle drei Bände - Kritik der politischen Ökonomie: Der Produktionsprozeß"))
  end)

  it("keeps ' - ' and colons without a space, which are part of the title", function()
    assert.are.equal("book::Von_den_Bakterien_zu_Bach_–_und_zurück",
      tu.book_tag("Von den Bakterien zu Bach – und zurück"))
    assert.are.equal("book::Teil_1:Anfang", tu.book_tag("Teil 1:Anfang"))
  end)

  it("keeps a title that starts with ': '", function()
    assert.are.equal("book::Titel", tu.book_tag(": Titel"))
  end)

  it("turns :: in the title into : so no extra tag level appears", function()
    assert.are.equal("book::Teil_1:Anfang", tu.book_tag("Teil 1::Anfang"))
  end)

  it("returns nil for an empty title", function()
    assert.are.equal(nil, tu.book_tag("   "))
    assert.are.equal(nil, tu.book_tag(nil))
  end)
end)

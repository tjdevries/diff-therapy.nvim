local dt = require "diff-therapy"

local eq = assert.are.same

describe("mergeconflict", function()
  describe("get_contents", function()
    it("should return the three splits, when no conflicts", function()
      local RUST_contents = [[fn main() {
    println!("Hello, this is the world!");
}]]

      local contents = dt.get_contents(vim.split(RUST_contents, "\n"))

      eq(contents.ours.lines, { "fn main() {", '    println!("Hello, this is the world!");', "}" })
      eq(contents.theirs.lines, { "fn main() {", '    println!("Hello, this is the world!");', "}" })
      eq(contents.base.lines, { "fn main() {", '    println!("Hello, this is the world!");', "}" })
    end)

    it("should return the three splits", function()
      local RUST_contents = [[fn main() {
<<<<<<< HEAD
    println!("Hello, this is the world!");
||||||| dfbeb76
    println!("Hello, world!");
=======
    println!("Hello, oh not conflict world!");
>>>>>>> master
}]]

      local contents = dt.get_contents(vim.split(RUST_contents, "\n"))

      eq(contents.ours.lines, { "fn main() {", '    println!("Hello, this is the world!");', "}" })
      eq(contents.theirs.lines, { "fn main() {", '    println!("Hello, oh not conflict world!");', "}" })
      eq(contents.base.lines, { "fn main() {", '    println!("Hello, world!");', "}" })

      -- eq(contents.ours.hunks, { { "fn main() {" }, { '    println!("Hello, this is the world!");' }, { "}" } })
      eq(contents.ours.hunks[3], contents.theirs.hunks[3])
    end)

    it("should treat near-miss markers as regular lines", function()
      local lines = {
        "<<<<<<<",
        "<<<<<<<HEAD",
        "|||||||",
        "|||||||base",
        "======",
        "========",
        "======= ",
        " =======",
        ">>>>>>>",
        ">>>>>>>main",
        " <<<<<<< HEAD",
      }

      local contents = dt.get_contents(lines)

      eq(contents.ours.lines, lines)
      eq(contents.theirs.lines, lines)
      eq(contents.base.lines, lines)
      eq(contents.ours.hunks[1].lines, lines)
      eq(contents.ours.hunks[2], nil)
    end)

    it("should split multiple conflicts with distinct hunks and empty sections", function()
      local lines = {
        "top",
        "<<<<<<< HEAD",
        "ours_1",
        "||||||| abc",
        "base_1",
        "=======",
        "theirs_1",
        ">>>>>>> branch",
        "mid",
        "<<<<<<< HEAD",
        "ours_2a",
        "ours_2b",
        "=======",
        ">>>>>>> branch",
        "bot",
      }

      local contents = dt.get_contents(lines)

      eq(contents.ours.lines, { "top", "ours_1", "mid", "ours_2a", "ours_2b", "bot" })
      eq(contents.base.lines, { "top", "base_1", "mid", "bot" })
      eq(contents.theirs.lines, { "top", "theirs_1", "mid", "bot" })

      eq(contents.ours.hunks[1].lines, { "top" })
      eq(contents.ours.hunks[2].lines, { "ours_1" })
      eq(contents.ours.hunks[3].lines, { "mid" })
      eq(contents.ours.hunks[4].lines, { "ours_2a", "ours_2b" })
      eq(contents.ours.hunks[5].lines, { "bot" })

      eq(contents.base.hunks[2].lines, { "base_1" })
      eq(contents.base.hunks[4], nil)
      eq(contents.theirs.hunks[2].lines, { "theirs_1" })
      eq(contents.theirs.hunks[4], nil)
    end)

    it("should handle empty input", function()
      local contents = dt.get_contents {}
      eq(contents.ours.lines, {})
      eq(contents.theirs.lines, {})
      eq(contents.base.lines, {})
      eq(contents.ours.hunks, {})
    end)
  end)
end)

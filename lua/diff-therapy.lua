local a = vim.api

local M = {}

local modes = {
  ALL = 1,
  OURS = 2,
  THEIRS = 3,
  BASE = 4,
}

local markers = {
  ours = "^<<<<<<< ",
  theirs = "^>>>>>>> ",
  base = "^||||||| ",
  delimiter = "^=======$",
}

local has_all_markers = function()
  for name, marker in pairs(markers) do
    if vim.fn.search(marker, "nw") == 0 then
      return name
    end
  end
end

M.start = function()
  local missing = has_all_markers()
  if missing then
    vim.notify(string.format("Missing marker: %s", missing), "error")
  end

  local contents = M.get_contents(a.nvim_buf_get_lines(0, 0, -1, false))
  local filetype = vim.bo.filetype

  vim.cmd [[tabnew]]
  local left = {
    win = a.nvim_get_current_win(),
    bufnr = a.nvim_get_current_buf(),
  }
  vim.cmd [[set diff]]

  vim.cmd [[belowright vnew]]
  local middle = {
    win = a.nvim_get_current_win(),
    bufnr = a.nvim_get_current_buf(),
  }
  vim.cmd [[set diff]]

  vim.cmd [[belowright vnew]]
  local right = {
    win = a.nvim_get_current_win(),
    bufnr = a.nvim_get_current_buf(),
  }
  vim.cmd [[set diff]]

  vim.cmd [[wincmd =]]

  a.nvim_buf_set_lines(left.bufnr, 0, -1, false, contents.ours.lines)
  a.nvim_buf_set_lines(right.bufnr, 0, -1, false, contents.theirs.lines)

  local base_ns = a.nvim_create_namespace "neogit.base"
  for idx, hunk in ipairs(contents.base.hunks) do
    local start = -1
    if idx == 1 then
      start = 0
    end

    if hunk.mode == modes.BASE then
      for _, line in ipairs(hunk.lines) do
        local buffer_line = a.nvim_buf_line_count(middle.bufnr) - 1

        a.nvim_buf_set_extmark(middle.bufnr, base_ns, buffer_line, 0, {
          virt_lines = { { { line } } },
        })

        a.nvim_buf_set_extmark(left.bufnr, base_ns, buffer_line, 0, {
          virt_lines = { { { "" } } },
        })
        a.nvim_buf_set_extmark(right.bufnr, base_ns, buffer_line, 0, {
          virt_lines = { { { "" } } },
        })
      end
    else
      a.nvim_buf_set_lines(middle.bufnr, start, -1, false, hunk.lines)
    end
  end

  for _, conf in ipairs { left, middle, right } do
    vim.bo[conf.bufnr].filetype = filetype
    vim.wo[conf.win].wrap = false

    -- 'scrollbind' on
    -- 'cursorbind' on
    -- 'scrollopt'  includes "hor"
  end

  -- Fix redraw bugs
  vim.cmd [[mode]]
end

local Contents = {}
Contents.__index = Contents

function Contents:new(mode)
  return setmetatable({ lines = {}, hunks = {}, mode = mode }, self)
end

function Contents:insert(mode, hunk, line)
  if not self.hunks[hunk] then
    self.hunks[hunk] = {
      lines = {},
      mode = mode,
    }
  end

  table.insert(self.hunks[hunk].lines, line)
  table.insert(self.lines, line)
end

M.get_contents = function(lines)
  local hunk = 1
  local mode = modes.ALL

  local contents = {
    ours = Contents:new(modes.OURS),
    theirs = Contents:new(modes.THEIRS),
    base = Contents:new(modes.BASE),
  }

  local ours_lines = contents.ours.lines
  local theirs_lines = contents.theirs.lines
  local base_lines = contents.base.lines
  local ours_hunks = contents.ours.hunks
  local theirs_hunks = contents.theirs.hunks
  local base_hunks = contents.base.hunks

  local ours_n, theirs_n, base_n = 0, 0, 0
  local ours_hl, theirs_hl, base_hl
  local ours_hn, theirs_hn, base_hn = 0, 0, 0

  local byte = string.byte
  local sub = string.sub
  local ALL, OURS, THEIRS, BASE = modes.ALL, modes.OURS, modes.THEIRS, modes.BASE

  for _, line in ipairs(lines) do
    local b0 = byte(line, 1)

    if b0 == 60 and sub(line, 1, 8) == "<<<<<<< " then
      -- Starting new diff
      hunk = hunk + 1
      mode = OURS
      ours_hl, theirs_hl, base_hl = nil, nil, nil
    elseif b0 == 124 and sub(line, 1, 8) == "||||||| " then
      mode = BASE
    elseif b0 == 61 and line == "=======" then
      mode = THEIRS
    elseif b0 == 62 and sub(line, 1, 8) == ">>>>>>> " then
      -- Ending the diff, so next line is good
      hunk = hunk + 1
      mode = ALL
      ours_hl, theirs_hl, base_hl = nil, nil, nil
    else
      if mode == ALL then
        if not ours_hl then
          ours_hl = {}
          ours_hunks[hunk] = { lines = ours_hl, mode = mode }
          ours_hn = 0
        end
        ours_hn = ours_hn + 1
        ours_hl[ours_hn] = line
        ours_n = ours_n + 1
        ours_lines[ours_n] = line

        if not theirs_hl then
          theirs_hl = {}
          theirs_hunks[hunk] = { lines = theirs_hl, mode = mode }
          theirs_hn = 0
        end
        theirs_hn = theirs_hn + 1
        theirs_hl[theirs_hn] = line
        theirs_n = theirs_n + 1
        theirs_lines[theirs_n] = line

        if not base_hl then
          base_hl = {}
          base_hunks[hunk] = { lines = base_hl, mode = mode }
          base_hn = 0
        end
        base_hn = base_hn + 1
        base_hl[base_hn] = line
        base_n = base_n + 1
        base_lines[base_n] = line
      elseif mode == OURS then
        if not ours_hl then
          ours_hl = {}
          ours_hunks[hunk] = { lines = ours_hl, mode = mode }
          ours_hn = 0
        end
        ours_hn = ours_hn + 1
        ours_hl[ours_hn] = line
        ours_n = ours_n + 1
        ours_lines[ours_n] = line
      elseif mode == THEIRS then
        if not theirs_hl then
          theirs_hl = {}
          theirs_hunks[hunk] = { lines = theirs_hl, mode = mode }
          theirs_hn = 0
        end
        theirs_hn = theirs_hn + 1
        theirs_hl[theirs_hn] = line
        theirs_n = theirs_n + 1
        theirs_lines[theirs_n] = line
      elseif mode == BASE then
        if not base_hl then
          base_hl = {}
          base_hunks[hunk] = { lines = base_hl, mode = mode }
          base_hn = 0
        end
        base_hn = base_hn + 1
        base_hl[base_hn] = line
        base_n = base_n + 1
        base_lines[base_n] = line
      else
        error "Unknown mode?"
      end
    end
  end

  return contents
end

return M

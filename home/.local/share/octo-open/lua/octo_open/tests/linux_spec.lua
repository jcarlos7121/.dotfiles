local T = require "octo_open.tests.harness"
local linux = require "octo_open.linux"

-- terminal_window ------------------------------------------------------------

local clients = {
  { address = "0xaaa", pid = 100, class = "kitty", focusHistoryID = 3 },
  { address = "0xbbb", pid = 200, class = "kitty", focusHistoryID = 1 },
  { address = "0xccc", pid = 300, class = "zen", focusHistoryID = 0 },
}
-- herdr client 1001 runs under kitty 100 (shell 1000 in between)
local parents = { [1001] = 1000, [1000] = 100, [100] = 1, [200] = 1, [300] = 1, [5000] = 1 }

T.test("picks the kitty window running herdr, not the newest kitty", function()
  T.eq(linux.terminal_window(clients, parents, { 1001 }), "0xaaa")
end)

T.test("among several herdr windows, the most recently focused wins", function()
  local more = { [2001] = 200 }
  for k, v in pairs(parents) do
    more[k] = v
  end
  T.eq(linux.terminal_window(clients, more, { 1001, 2001 }), "0xbbb")
end)

T.test("a herdr process outside any terminal falls back to the newest kitty", function()
  T.eq(linux.terminal_window(clients, parents, { 5000 }), "0xbbb")
end)

T.test("never picks a non-terminal window, and answers nil with no terminal", function()
  T.eq(linux.terminal_window({ clients[3] }, parents, { 1001 }), nil)
end)

T.test("survives a parent loop in the process table", function()
  T.eq(linux.terminal_window(clients, { [7] = 8, [8] = 7 }, { 7 }), "0xbbb")
end)

-- picker ---------------------------------------------------------------------

T.test("numbers every row and keeps tabs and newlines out of the text", function()
  local input = linux.picker_input {
    { primary = "1 · filial · nvim", secondary = "w4:p1 · ~/Development/app" },
    { primary = "Neovim 42\twith a tab", secondary = "" },
  }
  T.eq(input, "1\t1 · filial · nvim  ·  w4:p1 · ~/Development/app\n2\tNeovim 42 with a tab\n")
end)

T.test("reads back the chosen index and rejects anything else", function()
  T.eq(linux.picked_index("2\tNeovim 42\n", 2), 2)
  T.eq(linux.picked_index("", 2), nil)
  T.eq(linux.picked_index(nil, 2), nil)
  T.eq(linux.picked_index("3\tgone\n", 2), nil)
end)

-- with_exec ------------------------------------------------------------------

local entry = table.concat({
  "[Desktop Entry]",
  "Name=Browser",
  "Exec=omarchy-launch-browser %U",
  "MimeType=x-scheme-handler/http;x-scheme-handler/https;",
  "",
  "[Desktop Action new-window]",
  "Exec=omarchy-launch-browser --new-window",
}, "\n") .. "\n"

T.test("replaces only the main Exec line", function()
  local text, changed = linux.with_exec(entry, "/home/u/.local/bin/octo-open %U")
  T.eq(changed, true)
  T.eq(text:match "Exec=([^\n]*)", "/home/u/.local/bin/octo-open %U")
  T.eq(select(2, text:gsub("Exec=omarchy%-launch%-browser %-%-new%-window", "")), 1)
end)

T.test("reports no change when Exec already matches", function()
  local _, changed = linux.with_exec(entry, "omarchy-launch-browser %U")
  T.eq(changed, false)
end)

T.report()

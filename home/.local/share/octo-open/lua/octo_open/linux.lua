--- The Linux (Hyprland) side of octo_open: what Hammerspoon does on the Mac.
--- Only pure decisions live here, so they run under plain `lua` in tests; the
--- ~/.local/bin/octo-open entry point does the IO around them.
local M = {}

--- Terminal classes whose windows can host herdr.
M.terminal_classes = { kitty = true }

local function is_terminal(client)
  return client.class and M.terminal_classes[client.class] and client.mapped ~= false
end

--- Which terminal window to bring forward once Neovim has the link: the one
--- running a herdr client, most recently focused first; failing that, the most
--- recently focused terminal of any kind.
---@param clients table[] hyprctl clients: { address, pid, class, focusHistoryID, mapped }
---@param parents table<number, number> pid -> parent pid
---@param herdr_pids number[] every running herdr process
---@return string? address
function M.terminal_window(clients, parents, herdr_pids)
  local by_pid = {}
  for _, client in ipairs(clients) do
    if is_terminal(client) and client.pid then
      by_pid[client.pid] = client
    end
  end

  local function newer(a, b)
    return not b or (a.focusHistoryID or math.huge) < (b.focusHistoryID or math.huge)
  end

  local hosting
  for _, pid in ipairs(herdr_pids) do
    local current, steps = pid, 0
    while current and current > 1 and steps < 16 do
      local client = by_pid[current]
      if client then
        if newer(client, hosting) then
          hosting = client
        end
        break
      end
      current, steps = parents[current], steps + 1
    end
  end
  if hosting then
    return hosting.address
  end

  local newest
  for _, client in pairs(by_pid) do
    if newer(client, newest) then
      newest = client
    end
  end
  return newest and newest.address
end

--- The picker's input: one line per candidate, "<index>\t<primary>  <secondary>".
--- fzf shows the text after the tab and hands the whole line back.
---@param rows table[] { primary, secondary }
---@return string
function M.picker_input(rows)
  local lines = {}
  for index, row in ipairs(rows) do
    local text = row.primary or ""
    if row.secondary and row.secondary ~= "" then
      text = text .. "  ·  " .. row.secondary
    end
    lines[#lines + 1] = index .. "\t" .. text:gsub("[\t\n]", " ")
  end
  return table.concat(lines, "\n") .. "\n"
end

--- The index the picker returned, or nil when it was cancelled.
---@param output string? what fzf printed
---@param count number how many rows were offered
---@return number?
function M.picked_index(output, count)
  local index = tonumber((output or ""):match "^(%d+)\t")
  if index and index >= 1 and index <= count then
    return index
  end
  return nil
end

--- A desktop entry with its Exec= line replaced, and whether anything changed.
--- Only the [Desktop Entry] group's Exec is touched; actions keep theirs.
---@param text string the .desktop file
---@param command string the new Exec value
---@return string text, boolean changed
function M.with_exec(text, command)
  local out, changed, group = {}, false, nil
  for raw in (text .. (text:sub(-1) == "\n" and "" or "\n")):gmatch "(.-)\n" do
    local line = raw
    local header = line:match "^%[(.+)%]%s*$"
    if header then
      group = header
    elseif group == "Desktop Entry" and line:match "^Exec=" then
      local replacement = "Exec=" .. command
      changed = changed or line ~= replacement
      line = replacement
    end
    out[#out + 1] = line
  end
  return table.concat(out, "\n") .. "\n", changed
end

return M

-- Pins a window to the left of its workspace: Super + Shift + V on the focused
-- window floats it over a strip kept clear down the whole left edge, and the
-- other windows have the rest. On a scrolling workspace those become one
-- column at a time, so Super + Left and Right move among them beside the
-- pinned window. For a video to watch while working. Resize the pinned window
-- and the strip follows. Super + Shift + V again lets it go, from anywhere.
-- Super + D sets how many columns a scrolling workspace shows at once.
--
-- The window stays on its workspace. One window is pinned at a time.

local TAG = "pinned-left"
-- A browser window will not go narrower than 500.
local WIDTH = 500
local MARGIN = 10
local BORDER = 2
local TITLEBAR_HEIGHT = 30
local USUAL_COLUMN = 0.49
-- The least the others are left with, when the pinned window is made wider.
local LEAST_BESIDE = 360

-- How wide the pinned window is. Resizing it changes this: the strip follows.
local pin_width = MARGIN + WIDTH + MARGIN - BORDER * 2 - 4

-- Workspace id to its layout, for those whose left edge is being kept clear.
local stripped = {}
-- Workspace id to the width its columns had, as a share of the screen, for
-- those made one to a screen.
local widened = {}

-- How many columns to a screen each scrolling workspace was asked for with
-- Super + D, kept apart for with a window pinned and without: "2" and
-- "2:pinned". Kept in a file, to outlast a reload or a restart.
local CHOICES = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/omarchy-setup/columns"
local chosen = {}
do
  local file = io.open(CHOICES, "r")
  if file then
    for line in file:lines() do
      local key, count = line:match("^(%S+)%s+(%d)$")
      if key then
        chosen[key] = tonumber(count)
      end
    end
    file:close()
  end
end

local function save_choices()
  local lines = {}
  for key, count in pairs(chosen) do
    lines[#lines + 1] = key .. " " .. count
  end
  os.execute("mkdir -p '" .. CHOICES:match("^(.*)/[^/]*$") .. "'")
  local file = io.open(CHOICES, "w")
  if file then
    file:write(table.concat(lines, "\n"), "\n")
    file:close()
  end
end

-- A column's share of the screen for so many to fit across it.
local SHARES = { 1.0, 0.5, 0.3333 }

local function guarded(action, ...)
  local ok, problem = pcall(action, ...)
  if not ok then
    hl.exec_cmd("omarchy-notification-send 'Pin left' " .. string.format("%q", tostring(problem)))
  end
end

local function later(action, wait)
  hl.timer(function()
    guarded(action)
  end, { type = "oneshot", timeout = wait or 80 })
end

local function target(window)
  return "address:" .. window.address
end

local function pinned()
  for _, window in ipairs(hl.get_windows()) do
    if window.mapped and o.has_tag(window, TAG) then
      return window
    end
  end
end

local function tiled(window)
  return window.mapped and not window.floating and not window.hidden and (window.fullscreen or 0) == 0
end

local function ordinary(workspace)
  return workspace and workspace.id and not workspace.special
end

local function in_view(workspace)
  local active = hl.get_active_workspace()
  return ordinary(workspace) and active and active.id == workspace.id
end

local function tiled_windows(workspace)
  local found = {}
  for _, window in ipairs(hl.get_workspace_windows(tostring(workspace.id))) do
    if tiled(window) then
      found[#found + 1] = window
    end
  end
  return found
end

-- A workspace has one rule, and a new one takes the old one's place, so this
-- says the layout too: without it the workspace falls back to the default.
local function set_strip(workspace, on)
  if not ordinary(workspace) or (not on and not stripped[workspace.id]) then
    return
  end
  hl.workspace_rule({
    workspace = tostring(workspace.id),
    layout = workspace.tiled_layout,
    gaps_out = { top = MARGIN, right = MARGIN, bottom = MARGIN, left = on and pin_width + 8 or MARGIN },
  })
  stripped[workspace.id] = on and workspace.tiled_layout or nil
end

-- Notes how wide the workspace's columns are, as a share of the screen, before
-- the strip narrows them: the width to give them back.
local function remember_width(workspace, except)
  if widened[workspace.id] or workspace.tiled_layout ~= "scrolling" then
    return
  end
  local monitor = workspace.monitor or hl.get_active_monitor()
  local across = (monitor and monitor.width or 1366) - 48
  for _, window in ipairs(tiled_windows(workspace)) do
    if window.address ~= except.address then
      widened[workspace.id] = math.max(0.2, math.min(1, window.size.x / across))
      return
    end
  end
end

-- One column to a screen beside the pinned window, or the columns back as wide
-- as they were. Only the workspace in view can be told.
local function set_wide(workspace, on)
  if not in_view(workspace) or workspace.tiled_layout ~= "scrolling" then
    return
  end
  local id = workspace.id
  if on then
    widened[id] = widened[id] or USUAL_COLUMN
    hl.dispatch(hl.dsp.layout("colresize all " .. SHARES[math.min(chosen[id .. ":pinned"] or 1, 2)]))
  elseif widened[id] then
    local share = chosen[tostring(id)] and SHARES[chosen[tostring(id)]] or widened[id]
    hl.dispatch(hl.dsp.layout(string.format("colresize all %.4f", share)))
    widened[id] = nil
  end
end

-- The columns do not scroll to suit a change by themselves, and the focused
-- one is left hanging off an edge: focusing a tiled window brings it into view.
local function bring_into_view(workspace)
  if not in_view(workspace) then
    return
  end
  local focused = hl.get_active_window()
  local window = focused and tiled(focused) and focused or tiled_windows(workspace)[1]
  if window then
    hl.dispatch(hl.dsp.focus({ window = target(window) }))
  end
end

local function place(window, workspace)
  local monitor = workspace.monitor or hl.get_active_monitor()
  local reserved = monitor and monitor.reserved
  local bar = type(reserved) == "table" and (reserved.top or reserved[2]) or 0
  -- A floating browser window is given a title bar, drawn above the window.
  local titlebar = o.has_tag(window, "omarchy-titlebar") and TITLEBAR_HEIGHT or 0
  -- Edge to edge across the strip, so the columns scrolled off to the left do
  -- not show beside it.
  local x = (monitor and monitor.x or 0) + BORDER
  local width = pin_width
  local y = (monitor and monitor.y or 0) + bar + MARGIN + BORDER + titlebar
  local height = (monitor and monitor.height or 768) - bar - MARGIN * 2 - BORDER * 2 - titlebar
  local where = target(window)

  hl.dispatch(hl.dsp.window.float({ action = "on", window = where }))
  hl.dispatch(hl.dsp.window.resize({ x = width, y = height, relative = false, window = where }))
  hl.dispatch(hl.dsp.window.move({ x = x, y = y, relative = false, window = where }))
end

local function fitting(width, workspace)
  local monitor = workspace.monitor or hl.get_active_monitor()
  local most = (monitor and monitor.width or 1366) - LEAST_BESIDE
  return math.max(WIDTH, math.min(most, math.floor(width)))
end

local function pin(window, workspace)
  -- One already floating was pinned before a reload: at the width it has.
  if window.floating and not stripped[workspace.id] then
    pin_width = fitting(window.size.x, workspace)
  end
  if not stripped[workspace.id] then
    remember_width(workspace, window)
  end
  set_strip(workspace, true)
  place(window, workspace)
  later(function()
    -- Again once the window has taken its size, which can shift it.
    place(window, workspace)
    -- The columns are resized through the focused one, which the pinned
    -- window, floating, is not.
    bring_into_view(workspace)
    set_wide(workspace, true)
    later(function()
      bring_into_view(workspace)
    end, 150)
  end)
end

local function release(workspace)
  set_strip(workspace, false)
  set_wide(workspace, false)
  later(function()
    bring_into_view(workspace)
  end, 150)
end

-- The pinned window resized by hand: once it has stopped changing, it goes
-- back against the left edge at its new width and the strip is made to match,
-- so the others have what is left rather than lying under it.
local seen_width
local function follow_resize()
  local window = pinned()
  local home = window and window.workspace
  if not window or not window.floating or not ordinary(home) or not stripped[home.id] then
    seen_width = nil
    return
  end
  -- The workspace given another layout: its rule was replaced, the strip
  -- with it.
  if stripped[home.id] ~= home.tiled_layout then
    set_strip(home, true)
    later(function()
      place(window, home)
      bring_into_view(home)
      set_wide(home, true)
      later(function()
        bring_into_view(home)
      end, 150)
    end, 150)
    return
  end
  local width = window.size.x
  local settled = seen_width == width
  seen_width = width
  local monitor = home.monitor or hl.get_active_monitor()
  local out_of_place = math.abs(window.at.x - ((monitor and monitor.x or 0) + BORDER)) > 3
  if not settled or (math.abs(width - pin_width) <= 3 and not out_of_place) then
    return
  end
  pin_width = fitting(width, home)
  set_strip(home, true)
  place(window, home)
  later(function()
    place(window, home)
    bring_into_view(home)
  end, 150)
end

hl.timer(function()
  guarded(follow_resize)
end, { type = "repeat", timeout = 400 })

-- Puts things right after anything that can leave them wrong: the pinned
-- window minimised, closed or moved, or a workspace come back to.
local function reconcile()
  local window = pinned()
  local home = window and window.workspace
  local at = ordinary(home) and home.id or nil

  for id in pairs(stripped) do
    if id ~= at then
      release(hl.get_workspace(tostring(id)))
    end
  end
  local active = hl.get_active_workspace()
  if active and active.id and active.id ~= at and widened[active.id] then
    release(active)
  end
  if at and not stripped[at] then
    pin(window, home)
  end
end

local function reconcile_soon()
  later(reconcile)
end

hl.on("workspace.active", reconcile_soon)
hl.on("window.move_to_workspace", reconcile_soon)
hl.on("window.destroy", reconcile_soon)

-- A window opened beside the pinned one comes at the usual width.
hl.on("window.open", function(window)
  local workspace = window and window.workspace
  if ordinary(workspace) and widened[workspace.id] then
    later(function()
      set_wide(workspace, true)
      bring_into_view(workspace)
    end)
  end
end)

local function toggle()
  local current = pinned()
  if current then
    hl.dispatch(hl.dsp.window.tag({ tag = "-" .. TAG, window = target(current) }))
    hl.dispatch(hl.dsp.window.float({ action = "off", window = target(current) }))
    if ordinary(current.workspace) then
      release(current.workspace)
    end
    return
  end
  local window = hl.get_active_window()
  if not window or not tiled(window) or not ordinary(window.workspace) then
    return
  end
  hl.dispatch(hl.dsp.window.tag({ tag = "+" .. TAG, window = target(window) }))
  pin(window, window.workspace)
end

-- Super + Left and Right, beside a pinned window: among the other windows
-- only, never onto the pinned one, which would otherwise be the nearest
-- window to the left of everything.
local function step(direction)
  local window = pinned()
  local before = hl.get_active_window()
  local workspace = hl.get_active_workspace()
  local beside = window and ordinary(window.workspace) and workspace and window.workspace.id == workspace.id
  if not beside or not before then
    hl.dispatch(hl.dsp.focus({ direction = direction }))
    return
  end
  if before.address == window.address then
    local first = tiled_windows(workspace)[1]
    if first then
      hl.dispatch(hl.dsp.focus({ window = target(first) }))
    end
    return
  end
  if workspace.tiled_layout == "scrolling" then
    hl.dispatch(hl.dsp.layout("focus " .. direction))
  else
    hl.dispatch(hl.dsp.focus({ direction = direction }))
  end
  local after = hl.get_active_window()
  if after and after.address == window.address then
    hl.dispatch(hl.dsp.focus({ window = target(before) }))
  end
end

o.rebind("SUPER + LEFT", "Focus on left window", function()
  guarded(step, "l")
end)
o.rebind("SUPER + RIGHT", "Focus on right window", function()
  guarded(step, "r")
end)

-- Super + D: one, two or three columns to a screen on a scrolling workspace,
-- each press the next. Beside a pinned window they share what it leaves, one
-- or two.
local function cycle_columns()
  local workspace = hl.get_active_workspace()
  if not ordinary(workspace) then
    return
  end
  if workspace.tiled_layout ~= "scrolling" then
    hl.exec_cmd("omarchy-notification-send 'Columns' 'Only on a scrolling workspace'")
    return
  end
  local window = pinned()
  local beside = window and ordinary(window.workspace) and window.workspace.id == workspace.id
  local key = beside and workspace.id .. ":pinned" or tostring(workspace.id)
  -- Beside a pinned window there is room for one or two, not three.
  local most = beside and 2 or #SHARES
  local count = math.min(chosen[key] or (beside and 1 or 2), most) % most + 1
  chosen[key] = count
  save_choices()
  -- The columns are resized through the focused one.
  local focused = hl.get_active_window()
  if not focused or not tiled(focused) then
    bring_into_view(workspace)
  end
  hl.dispatch(hl.dsp.layout("colresize all " .. SHARES[count]))
  later(function()
    bring_into_view(workspace)
  end, 120)
end

o.bind("SUPER + D", "Columns to a screen: 1, 2, 3", function()
  guarded(cycle_columns)
end)

-- For calling from outside: hyprctl dispatch o.pin_left.toggle.
o.pin_left = {
  toggle = function()
    guarded(toggle)
  end,
  columns = function()
    guarded(cycle_columns)
  end,
  left = function()
    guarded(step, "l")
  end,
  right = function()
    guarded(step, "r")
  end,
}

o.bind("SUPER + SHIFT + V", "Pin window to the left", function()
  guarded(toggle)
end)

-- A reload of the config forgets the strip: pin again what was pinned.
later(reconcile, 300)

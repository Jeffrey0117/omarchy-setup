-- A window that follows: Super + Shift + V marks the focused window, and from
-- then on it moves to whichever workspace is switched to. For keeping a video
-- in view while moving between workspaces. Super + Shift + V again lets it go.
--
-- Where it sits depends on how the workspace lays its windows out:
--   dwindle    tiled at the top of the left column, as tall as a 16:9 video is
--              for its width, with the window that was there moved under it.
--   scrolling  docked: floating over a strip kept clear down the whole left
--              edge, with the columns beside it one at a time, so Super + Left
--              and Right move among those alone.
--
-- A prototype.

local TAG = "follows"
local DOCKED = "follows-docked"
local RATIO = 9 / 16
-- How wide the docked window is, and the room left around it. A browser
-- window will not go narrower than 500, and one asked to is put back off
-- centre.
local DOCK_WIDTH = 500
local DOCK_MARGIN = 10
local TITLEBAR_HEIGHT = 30

local function later(action)
  hl.timer(action, { type = "oneshot", timeout = 80 })
end

local function guarded(action, ...)
  local ok, problem = pcall(action, ...)
  if not ok then
    hl.exec_cmd("omarchy-notification-send 'Follow window' " .. string.format("%q", tostring(problem)))
  end
end

-- The workspaces whose left edge is being kept clear.
local stripped = {}

-- Keeps a workspace's left edge clear, or gives it back. A workspace has one
-- rule, and a new one takes the old one's place, so this says the layout too:
-- without it the workspace would fall back to the default layout.
local function set_strip(workspace, on)
  if not workspace or not workspace.id then
    return
  end
  if not on and not stripped[workspace.id] then
    return
  end
  local gap = DOCK_MARGIN
  hl.workspace_rule({
    workspace = tostring(workspace.id),
    layout = workspace.tiled_layout,
    gaps_out = { top = gap, right = gap, bottom = gap, left = on and gap + DOCK_WIDTH + gap or gap },
  })
  stripped[workspace.id] = on or nil
end

-- The scrolling workspaces whose columns have been made a screenful wide.
local widened = {}

-- On the workspace in view: one column at a time beside the docked window, or
-- the columns back at the width the config gives them.
local function widen(workspace, on)
  local active = hl.get_active_workspace()
  if not workspace or not workspace.id or not active or active.id ~= workspace.id then
    return
  end
  if workspace.tiled_layout ~= "scrolling" or (not on and not widened[workspace.id]) then
    return
  end
  local ok, usual = pcall(hl.get_config, "scrolling:column_width")
  local width = on and 1.0 or (ok and tonumber(usual) or 0.49)
  hl.dispatch(hl.dsp.layout("colresize all " .. tostring(width)))
  widened[workspace.id] = on or nil
end

local function follower()
  for _, window in ipairs(hl.get_windows()) do
    if window.mapped and o.has_tag(window, TAG) then
      return window
    end
  end
end

local function target(window)
  return "address:" .. window.address
end

local function tag(window, name, on)
  hl.dispatch(hl.dsp.window.tag({ tag = (on and "+" or "-") .. name, window = target(window) }))
end

local function docked(window)
  return o.has_tag(window, DOCKED)
end

local function tiled(window)
  return window.mapped and not window.floating and not window.hidden and (window.fullscreen or 0) == 0
end

-- The follower as it should be for moving: tiled, or floating because docked.
local function movable(window)
  return window.mapped and (window.fullscreen or 0) == 0 and (docked(window) or not window.floating)
end

-- The tiled window nearest the workspace's top-left corner, the follower aside.
local function top_left(workspace, except)
  local best
  for _, window in ipairs(hl.get_workspace_windows(tostring(workspace.id))) do
    if tiled(window) and window.address ~= except.address then
      if not best or window.at.x < best.at.x or (window.at.x == best.at.x and window.at.y < best.at.y) then
        best = window
      end
    end
  end
  return best
end

local function refocus(focused, moved)
  if focused and focused.mapped and (not moved or focused.address ~= moved.address) then
    hl.dispatch(hl.dsp.focus({ window = target(focused) }))
  end
end

-- Floats the window over the whole of the workspace's left strip.
local function dock(window, workspace)
  local monitor = workspace.monitor or hl.get_active_monitor()
  local reserved = monitor and monitor.reserved
  local bar = type(reserved) == "table" and (reserved.top or reserved[2]) or 0
  local border = 2
  local x = (monitor and monitor.x or 0) + DOCK_MARGIN + border
  -- A floating browser window is given a title bar, drawn above the window.
  local titlebar = o.has_tag(window, "omarchy-titlebar") and TITLEBAR_HEIGHT or 0
  local y = (monitor and monitor.y or 0) + bar + DOCK_MARGIN + border + titlebar
  local where = target(window)
  -- The whole height of the strip, so nothing shows under it.
  local height = (monitor and monitor.height or 768) - bar - DOCK_MARGIN * 2 - border * 2 - titlebar

  set_strip(workspace, true)
  tag(window, DOCKED, true)
  hl.dispatch(hl.dsp.window.float({ action = "on", window = where }))
  hl.dispatch(hl.dsp.window.resize({ x = DOCK_WIDTH, y = height, relative = false, window = where }))
  hl.dispatch(hl.dsp.window.move({ x = x, y = y, relative = false, window = where }))
  -- Again once the window has taken its size, which can shift it.
  later(function()
    hl.dispatch(hl.dsp.window.move({ x = x, y = y, relative = false, window = where }))
    widen(workspace, true)
    -- The columns do not scroll to suit the strip by themselves, and the
    -- focused one is left hanging off the right edge: focusing it again
    -- brings it into view.
    hl.timer(function()
      local focused = hl.get_active_window()
      if focused and tiled(focused) and focused.workspace and focused.workspace.id == workspace.id then
        hl.dispatch(hl.dsp.focus({ window = target(focused) }))
      end
    end, { type = "oneshot", timeout = 150 })
  end)
end

local function clear_strip(workspace)
  set_strip(workspace, false)
end

local function settle(workspace)
  local window = follower()
  if not window or not workspace or workspace.special or not workspace.id then
    return
  end
  if window.workspace and window.workspace.id == workspace.id then
    return
  end
  if not movable(window) then
    return
  end

  local focused = hl.get_active_window()
  local left = window.workspace
  local where = target(window)
  local was_docked = docked(window)

  if workspace.tiled_layout == "scrolling" then
    hl.dispatch(hl.dsp.window.move({ workspace = tostring(workspace.id), follow = false, window = where }))
    dock(window, workspace)
    clear_strip(left)
    later(function()
      refocus(focused, follower())
    end)
    return
  end

  local anchor = top_left(workspace, window)
  local above = anchor ~= nil and workspace.tiled_layout == "dwindle"
  local room = anchor and anchor.size.y or 0
  if above then
    -- The next window to join the layout splits the focused one, on the side
    -- asked for.
    hl.dispatch(hl.dsp.focus({ window = target(anchor) }))
    hl.dispatch(hl.dsp.layout("preselect u"))
  end
  hl.dispatch(hl.dsp.window.move({ workspace = tostring(workspace.id), follow = false, window = where }))
  if was_docked then
    tag(window, DOCKED, false)
    hl.dispatch(hl.dsp.window.float({ action = "off", window = where }))
    clear_strip(left)
  end

  -- Once the layout has taken it in: the height of a video, and the focus
  -- back where it was.
  later(function()
    local moved = follower()
    if moved and above and tiled(moved) then
      -- Never so tall that the window under it is left less than a strip.
      local want = math.min(math.floor(moved.size.x * RATIO + 0.5), room - 200)
      local change = want - moved.size.y
      if want > 120 and math.abs(change) > 4 then
        hl.dispatch(hl.dsp.window.resize({ x = 0, y = change, relative = true, window = target(moved) }))
      end
    end
    refocus(focused, moved)
  end)
end

-- Puts things right after anything that can leave them wrong: the window
-- minimised, closed, or moved by hand, or a workspace come back to. A strip is
-- given back when the docked window is no longer in it, and the window docks
-- or tiles again to suit the workspace it has landed in.
local function reconcile()
  local window = follower()
  local home = window and window.workspace
  local docked_at = window and docked(window) and home and not home.special and home.id or nil
  local active = hl.get_active_workspace()

  for id in pairs(stripped) do
    if id ~= docked_at then
      set_strip(hl.get_workspace(tostring(id)), false)
    end
  end
  if active and active.id and widened[active.id] and active.id ~= docked_at then
    widen(active, false)
  end

  if not window or not home or home.special or not home.id then
    return
  end
  if home.tiled_layout == "scrolling" then
    if (docked(window) and not stripped[home.id]) or tiled(window) then
      dock(window, home)
    end
  elseif docked(window) then
    tag(window, DOCKED, false)
    hl.dispatch(hl.dsp.window.float({ action = "off", window = target(window) }))
  end
end

local function reconcile_soon()
  later(function()
    guarded(reconcile)
  end)
end

hl.on("workspace.active", function(workspace)
  guarded(settle, workspace or hl.get_active_workspace())
  reconcile_soon()
end)
hl.on("window.move_to_workspace", reconcile_soon)
hl.on("window.destroy", reconcile_soon)

-- A window opened beside the docked one comes at the usual width.
hl.on("window.open", function(window)
  local docked_window = follower()
  local workspace = window and window.workspace
  if docked_window and docked(docked_window) and workspace and widened[workspace.id] then
    later(function()
      guarded(widen, workspace, true)
    end)
  end
end)

local function toggle()
  local current = follower()
  if current then
    if docked(current) then
      tag(current, DOCKED, false)
      hl.dispatch(hl.dsp.window.float({ action = "off", window = target(current) }))
      clear_strip(current.workspace)
      widen(current.workspace, false)
    end
    tag(current, TAG, false)
    hl.exec_cmd("omarchy-notification-send 'Follow window' 'Off'")
    return
  end
  local window = hl.get_active_window()
  if not window or not tiled(window) then
    return
  end
  tag(window, TAG, true)
  local workspace = window.workspace
  if workspace and workspace.id and workspace.tiled_layout == "scrolling" then
    dock(window, workspace)
  end
  hl.exec_cmd("omarchy-notification-send 'Follow window' 'On: this window follows you across workspaces'")
end

o.bind("SUPER + SHIFT + V", "Window follows across workspaces", function()
  guarded(toggle)
end)

-- A reload of the config forgets the strips, and sets the workspaces' layouts
-- again: once it has, put the window on a scrolling workspace back in its dock.
later(function()
  local window = follower()
  local workspace = window and window.workspace
  if workspace and workspace.id and workspace.tiled_layout == "scrolling" and (docked(window) or tiled(window)) then
    guarded(dock, window, workspace)
  end
end)

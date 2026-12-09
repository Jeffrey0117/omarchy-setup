-- A window that follows: Super + Shift + V marks the focused window, and from
-- then on it moves to whichever workspace is switched to and tiles itself at
-- the top of the left column there, as tall as a 16:9 video is for its width,
-- with the window that was there moved down under it. For keeping a video in
-- view while moving between workspaces. Super + Shift + V again lets it go.
--
-- A prototype. On a dwindle workspace it lands above the top-left window; on a
-- scrolling one it joins as a column of its own.

local TAG = "follows"
local RATIO = 9 / 16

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

local function tiled(window)
  return window.mapped and not window.floating and not window.hidden and (window.fullscreen or 0) == 0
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

local function settle(workspace)
  local window = follower()
  if not window or not workspace or workspace.special or not workspace.id then
    return
  end
  if window.workspace and window.workspace.id == workspace.id then
    return
  end
  if not tiled(window) then
    return
  end

  local focused = hl.get_active_window()
  local anchor = top_left(workspace, window)
  local above = anchor ~= nil and workspace.tiled_layout == "dwindle"

  if above then
    -- The next window to arrive splits the focused one, on the side asked for.
    hl.dispatch(hl.dsp.focus({ window = target(anchor) }))
    hl.dispatch(hl.dsp.layout("preselect u"))
  end
  hl.dispatch(hl.dsp.window.move({ workspace = tostring(workspace.id), follow = false, window = target(window) }))

  -- Once the layout has taken it in: the height of a video, and the focus
  -- back where it was.
  hl.timer(function()
    local moved = follower()
    if moved and above and tiled(moved) then
      local want = math.floor(moved.size.x * RATIO + 0.5)
      local change = want - moved.size.y
      if math.abs(change) > 4 then
        hl.dispatch(hl.dsp.window.resize({ x = 0, y = change, relative = true, window = target(moved) }))
      end
    end
    if focused and focused.mapped and (not moved or focused.address ~= moved.address) then
      hl.dispatch(hl.dsp.focus({ window = target(focused) }))
    end
  end, { type = "oneshot", timeout = 80 })
end

hl.on("workspace.active", function(workspace)
  local ok, problem = pcall(settle, workspace or hl.get_active_workspace())
  if not ok then
    hl.exec_cmd("omarchy-notification-send 'Follow window' " .. string.format("%q", tostring(problem)))
  end
end)

local function toggle()
  local current = follower()
  if current then
    hl.dispatch(hl.dsp.window.tag({ tag = "-" .. TAG, window = current }))
    hl.exec_cmd("omarchy-notification-send 'Follow window' 'Off'")
    return
  end
  local window = hl.get_active_window()
  if not window then
    return
  end
  hl.dispatch(hl.dsp.window.tag({ tag = "+" .. TAG, window = window }))
  hl.exec_cmd("omarchy-notification-send 'Follow window' 'On: this window follows you across workspaces'")
end

o.bind("SUPER + SHIFT + V", "Window follows across workspaces", toggle)

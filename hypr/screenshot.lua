-- Super + Shift + T takes a screenshot, as Print does (Omarchy's own Activity
-- was on it; btop is still in the launcher). While the picker is up, the
-- right mouse button puts it away without taking anything, as Esc does.
--
-- Omasnap has no such button of its own, but started again while its picker
-- is up it only closes it. So the button is bound to that, and only while a
-- picker started from here is on screen: the bind is made the first time and
-- from then on turned on and off, since unbinding a chord takes every bind
-- on it. A picker's layer and the annotator's have the same name, and in the
-- annotator the right button has a use of its own, hence `armed`.
local armed = false
local layers = 0
local cancel = nil

-- Any unbind of the chord expires the handle, and Hyprland dereferences an
-- expired handle in every method but tostring().
local function alive(keybind)
  return keybind ~= nil and tostring(keybind) ~= "HL.Keybind(expired)"
end

local function shoot()
  armed = true
  hl.exec_cmd("omarchy-capture-screenshot")
end
o.bind_commands[shoot] = "omarchy-capture-screenshot"
-- To try it without the keyboard: hyprctl repl 'o.screenshot()', and whether
-- the right button is taken just now: hyprctl repl 'return o.screenshot_cancels()'
o.screenshot = shoot
o.screenshot_cancels = function()
  return alive(cancel) and cancel:is_enabled()
end

o.rebind("SUPER + SHIFT + T", "截圖", shoot)
o.rebind("PRINT", "Screenshot", shoot)

hl.on("layer.opened", function(layer)
  if layer.namespace ~= "omasnap" or not armed then
    return
  end
  layers = layers + 1
  if not alive(cancel) then
    cancel = hl.bind("mouse:273", hl.dsp.exec_cmd("omarchy-capture-screenshot"))
  end
  cancel:set_enabled(true)
end)

hl.on("layer.closed", function(layer)
  if layer.namespace ~= "omasnap" then
    return
  end
  if layers > 0 then
    layers = layers - 1
  end
  if layers == 0 then
    armed = false
    if alive(cancel) then
      cancel:set_enabled(false)
    end
  end
end)

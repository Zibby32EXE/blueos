local app = {
  name = "about",
  title = "About BlueOS",
  description = "System information",
  width = 46,
  height = 15,
  singleton = true
}

function app.create(api)
  return setmetatable({}, {__index = app})
end

function app:render(context)
  local C = context.api.ui.C
  local peripherals = context.api.peripherals
  local network = context.api.network
  local width, height = context.screen.w, context.screen.h
  local label = os.getComputerLabel() or "unlabeled"
  local lines = {
    ("BlueOS %s"):format(context.api.version),
    ("Computer: %s (#%d)"):format(label, os.getComputerID()),
    ("Screen: %dx%d"):format(width, height),
    ("Monitors: %d%s"):format(#peripherals.monitors, context.api.config.mirror and " mirrored" or " idle"),
    ("Printer: %s"):format(peripherals.printer and "ready" or "not found"),
    ("Speaker: %s"):format(peripherals.speaker and "ready" or "not found"),
    ("Network: %s on channel %d"):format(network:status(), context.api.networkChannel),
    "F1 launcher  Tab switch  Esc close",
    "F2 refresh peripherals"
  }
  for index, line in ipairs(lines) do
    if index <= context.h then
      local color = index == 1 and C.cyan or C.white
      context.screen:put(context.x, context.y + index - 1, line, color, C.black)
    end
  end
end

function app:key(context, keyCode)
  if keyCode == context.api.ui.keys.f2 then
    context.api.refreshPeripherals()
    context.api.notify("Peripherals refreshed")
    return true
  end
  return false
end

return app

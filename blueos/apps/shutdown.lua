local app = {
  name = "shutdown",
  title = "Shutdown",
  description = "Safely power off the computer",
  width = 48,
  height = 12,
  singleton = true
}

function app.create(api)
  return setmetatable({}, {__index = app})
end

function app:shutdown(context)
  local C = context.api.ui.C
  local message = "You can safely turn off your PC, rig or other stuff."
  context.screen:clear(context.api.ui.theme.bg)
  local lines = context.api.ui.wrap(message, context.screen.w)
  local y = math.max(1, math.floor((context.screen.h - #lines) / 2))
  for index, line in ipairs(lines) do
    context.screen:put(math.max(1, math.floor((context.screen.w - #line) / 2)), y + index - 1, line, C.white, C.black)
  end
  context.screen:present()
  os.sleep(3)
  os.shutdown()
end

function app:render(context)
  local C = context.api.ui.C
  context.screen:put(context.x, context.y, "Shut down this computer?", C.yellow, C.black)
  context.screen:put(context.x, context.y + 2, "The computer will power off after confirmation.", C.white, C.black)
  context.screen:put(context.x, context.y + context.h - 2, "Enter confirm  Esc cancel", C.lightGray, C.black)
  context.screen:put(context.x, context.y + context.h - 1, "Unsaved work may be lost.", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.enter then
    self:shutdown(context)
    return true
  end
  return false
end

return app

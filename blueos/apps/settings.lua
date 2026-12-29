local options = {
  {key = "mirror", label = "Mirror desktop to monitors"},
  {key = "bootChime", label = "Play boot chime"},
  {key = "networkNotifications", label = "Show chat notifications"},
  {key = "networkBeep", label = "Play remote network beeps"},
  {key = "screensaver", label = "Enable idle screensaver"},
  {key = "soundEffects", label = "Enable interface sound effects"}
}

local app = {
  name = "settings",
  title = "Settings",
  description = "Configure BlueOS",
  width = 48,
  height = 14,
  singleton = true
}

function app.create(api)
  return setmetatable({selected = 1}, {__index = app})
end

function app:render(context)
  local C = context.api.ui.C
  for index, option in ipairs(options) do
    if index <= context.h - 2 then
      local selected = index == self.selected
      local enabled = context.api.config[option.key]
      local label = string.format("%s [%s] %s", selected and ">" or " ", enabled and "x" or " ", option.label)
      context.screen:put(
        context.x,
        context.y + index - 1,
        label,
        selected and C.yellow or C.white,
        selected and C.blue or C.black
      )
    end
  end
  context.screen:put(
    context.x,
    context.y + context.h - 2,
    "BlueNet channel " .. tostring(context.api.networkChannel),
    C.lightGray,
    C.black
  )
  context.screen:put(context.x, context.y + context.h - 1, "Enter toggle  F2 refresh hardware", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.up then
    self.selected = math.max(1, self.selected - 1)
    return true
  elseif keyCode == keys.down then
    self.selected = math.min(#options, self.selected + 1)
    return true
  elseif keyCode == keys.enter or keyCode == keys.left or keyCode == keys.right then
    local option = options[self.selected]
    local value = not context.api.config[option.key]
    if option.key == "mirror" then
      context.api.setMirror(value)
    else
      context.api.setConfig(option.key, value)
    end
    return true
  elseif keyCode == keys.f2 then
    context.api.refreshPeripherals()
    context.api.notify("Peripherals refreshed")
    return true
  end
  return false
end

return app

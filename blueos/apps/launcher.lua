local app = {
  name = "launcher",
  title = "Application Launcher",
  description = "Browse installed apps",
  width = 46,
  height = 16,
  singleton = true
}

function app.create(api)
  return setmetatable({
    apps = api.getApps(),
    selected = 1,
    top = 1
  }, {__index = app})
end

function app:render(context)
  local C = context.api.ui.C
  local visible = math.max(1, context.h - 1)
  if self.selected < self.top then self.top = self.selected end
  if self.selected >= self.top + visible then self.top = self.selected - visible + 1 end
  for row = 1, visible do
    local index = self.top + row - 1
    local definition = self.apps[index]
    if definition then
      local selected = index == self.selected
      local prefix = selected and "> " or "  "
      local label = string.format("%s%2d %-10s %s", prefix, index, definition.name, definition.description)
      context.screen:put(
        context.x,
        context.y + row - 1,
        label,
        selected and C.yellow or C.white,
        selected and C.blue or C.black
      )
    end
  end
  context.screen:put(context.x, context.y + context.h - 1, "Enter open  Esc close", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.up then
    self.selected = math.max(1, self.selected - 1)
    return true
  elseif keyCode == keys.down then
    self.selected = math.min(#self.apps, self.selected + 1)
    return true
  elseif keyCode == keys.enter then
    local definition = self.apps[self.selected]
    if definition then context.api.openApp(definition.name) end
    return true
  end
  return false
end

function app:char(context, char)
  local index = tonumber(char)
  if index and index >= 1 and index <= #self.apps then
    self.selected = index
    local definition = self.apps[index]
    if definition then context.api.openApp(definition.name) end
    return true
  end
  return false
end

function app:mouse(context, action, button, x, y)
  if action ~= "click" then return end
  local row = y - context.y + 1
  local visible = math.max(1, context.h - 1)
  if row >= 1 and row <= visible then
    local index = self.top + row - 1
    local definition = self.apps[index]
    if definition then
      self.selected = index
      context.api.openApp(definition.name)
    end
  end
end

return app

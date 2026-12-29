local palette = {"b", "3", "9", "d", "4", "e", "a", "0", "7", "f"}

local app = {
  name = "paint",
  title = "Paint",
  description = "Draw a color pixel canvas",
  width = 34,
  height = 14,
  singleton = true
}

function app.create(api)
  local pixels = {}
  for y = 1, 6 do
    pixels[y] = string.rep("f", 24)
  end
  return setmetatable({
    pixels = pixels,
    cx = 1,
    cy = 1,
    colorIndex = 1
  }, {__index = app})
end

function app:drawAt(context, x, y)
  local canvasX = context.x
  local canvasY = context.y + 1
  if x < canvasX or x >= canvasX + 24 or y < canvasY or y >= canvasY + 6 then return end
  self.cx = x - canvasX + 1
  self.cy = y - canvasY + 1
  local color = palette[self.colorIndex]
  self.pixels[self.cy] = self.pixels[self.cy]:sub(1, self.cx - 1) .. color .. self.pixels[self.cy]:sub(self.cx + 1)
end

function app:render(context)
  local C = context.api.ui.C
  context.screen:put(
    context.x,
    context.y,
    "Color " .. self.colorIndex .. "/" .. #palette,
    C.yellow,
    C.black
  )
  for y = 1, math.min(6, context.h - 2) do
    context.screen:putBlit(
      context.x,
      context.y + y,
      string.rep(" ", 24),
      string.rep(C.white, 24),
      self.pixels[y]
    )
  end
  if self.cy <= context.h - 2 then
    local background = self.pixels[self.cy]:sub(self.cx, self.cx)
    context.screen:putBlit(context.x + self.cx - 1, context.y + 1 + self.cy - 1, "+", C.yellow, background)
  end
  context.screen:put(context.x, context.y + context.h - 2, "Arrows move  Space draw", C.lightGray, C.black)
  context.screen:put(context.x, context.y + context.h - 1, "B color  C clear  Mouse draw", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.left then
    self.cx = math.max(1, self.cx - 1)
    return true
  elseif keyCode == keys.right then
    self.cx = math.min(24, self.cx + 1)
    return true
  elseif keyCode == keys.up then
    self.cy = math.max(1, self.cy - 1)
    return true
  elseif keyCode == keys.down then
    self.cy = math.min(6, self.cy + 1)
    return true
  end
  return false
end

function app:char(context, char)
  if char == " " then
    local current = self.pixels[self.cy]:sub(self.cx, self.cx)
    local color = current == palette[self.colorIndex] and "f" or palette[self.colorIndex]
    self.pixels[self.cy] = self.pixels[self.cy]:sub(1, self.cx - 1) .. color .. self.pixels[self.cy]:sub(self.cx + 1)
    return true
  elseif char == "b" then
    self.colorIndex = self.colorIndex == #palette and 1 or self.colorIndex + 1
    return true
  elseif char == "c" then
    for y = 1, #self.pixels do self.pixels[y] = string.rep("f", 24) end
    return true
  end
  return false
end

function app:mouse(context, action, button, x, y)
  if action == "click" or action == "drag" then self:drawAt(context, x, y) end
end

return app

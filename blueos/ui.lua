local keys = _G.keys or {
  esc = 1,
  backspace = 14,
  tab = 15,
  enter = 28,
  space = 57,
  f1 = 59,
  f2 = 60,
  f3 = 61,
  f4 = 62,
  f5 = 63,
  f6 = 64,
  up = 200,
  down = 208,
  left = 203,
  right = 205,
  home = 199,
  ending = 207,
  delete = 211
}

local C = {
  white = "0",
  orange = "1",
  magenta = "2",
  lightBlue = "3",
  yellow = "4",
  lime = "5",
  pink = "6",
  gray = "7",
  lightGray = "8",
  cyan = "9",
  purple = "a",
  blue = "b",
  brown = "c",
  green = "d",
  red = "e",
  black = "f"
}

local theme = {
  bg = C.black,
  panel = C.blue,
  panelInactive = C.gray,
  text = C.white,
  accent = C.cyan,
  warning = C.yellow,
  error = C.red,
  success = C.green
}

local function clamp(value, minimum, maximum)
  if minimum > maximum then return minimum end
  return math.max(minimum, math.min(maximum, value))
end

local function trim(value)
  return tostring(value):match("^%s*(.-)%s*$")
end

local function wrap(value, width)
  if width < 1 then return {tostring(value)} end
  local lines = {}
  local current = ""
  local text = tostring(value)
  for index = 1, #text do
    local char = text:sub(index, index)
    if char == "\n" then
      table.insert(lines, current)
      current = ""
    elseif #current >= width then
      table.insert(lines, current)
      current = char
    else
      current = current .. char
    end
  end
  table.insert(lines, current)
  return lines
end

local function pad(value, width, char)
  value = tostring(value)
  if #value >= width then return value:sub(1, width) end
  return value .. string.rep(char, width - #value)
end

local Screen = {}
Screen.__index = Screen

function Screen.new(targets)
  local width, height = term.getSize()
  local self = setmetatable({
    targets = targets or {term},
    w = width,
    h = height,
    chars = {},
    fg = {},
    bg = {}
  }, Screen)
  self:clear(theme.bg)
  return self
end

function Screen:clear(background)
  background = background or theme.bg
  for y = 1, self.h do
    self.chars[y] = string.rep(" ", self.w)
    self.fg[y] = string.rep(C.white, self.w)
    self.bg[y] = string.rep(background, self.w)
  end
end

function Screen:putBlit(x, y, text, foreground, background)
  text = tostring(text)
  foreground = foreground or string.rep(C.white, #text)
  background = background or string.rep(theme.bg, #text)
  if #foreground == 1 and #text > 1 then foreground = string.rep(foreground, #text) end
  if #background == 1 and #text > 1 then background = string.rep(background, #text) end
  if y < 1 or y > self.h then return end
  for index = 1, #text do
    local px = x + index - 1
    if px >= 1 and px <= self.w then
      local char = text:sub(index, index)
      local fg = foreground:sub(index, index)
      local bg = background:sub(index, index)
      if fg == "" then fg = C.white end
      if bg == "" then bg = theme.bg end
      self.chars[y] = self.chars[y]:sub(1, px - 1) .. char .. self.chars[y]:sub(px + 1)
      self.fg[y] = self.fg[y]:sub(1, px - 1) .. fg .. self.fg[y]:sub(px + 1)
      self.bg[y] = self.bg[y]:sub(1, px - 1) .. bg .. self.bg[y]:sub(px + 1)
    end
  end
end

function Screen:put(x, y, text, foreground, background)
  text = tostring(text)
  self:putBlit(x, y, text, foreground or C.white, background or theme.bg)
end

function Screen:fill(x, y, width, height, char, foreground, background)
  if width <= 0 or height <= 0 then return end
  char = char or " "
  foreground = foreground or C.white
  background = background or theme.bg
  for row = y, y + height - 1 do
    self:putBlit(x, row, string.rep(char, width), string.rep(foreground, width), string.rep(background, width))
  end
end

function Screen:box(x, y, width, height, title, options)
  if width < 2 or height < 2 then return end
  options = options or {}
  local foreground = options.fg or theme.text
  local background = options.bg or theme.panel
  self:fill(x, y, width, height, " ", foreground, background)
  local label = title and (" " .. title .. " ") or ""
  local top
  if #label > 0 and #label <= width - 2 then
    top = "+" .. label .. string.rep("-", width - 2 - #label) .. "+"
  else
    top = "+" .. string.rep("-", width - 2) .. "+"
  end
  local bottom = "+" .. string.rep("-", width - 2) .. "+"
  self:put(x, y, top, foreground, background)
  self:put(x, y + height - 1, bottom, foreground, background)
  for row = y + 1, y + height - 2 do
    self:put(x, row, "|", foreground, background)
    self:put(x + width - 1, row, "|", foreground, background)
  end
end

function Screen:present()
  for _, target in ipairs(self.targets) do
    pcall(function()
      local targetWidth, targetHeight = target.getSize()
      for y = 1, targetHeight do
        local chars = y <= self.h and self.chars[y] or ""
        local foreground = y <= self.h and self.fg[y] or ""
        local background = y <= self.h and self.bg[y] or ""
        target.setCursorPos(1, y)
        target.blit(
          pad(chars, targetWidth, " "),
          pad(foreground, targetWidth, C.white),
          pad(background, targetWidth, theme.bg)
        )
      end
      target.setCursorBlink(false)
    end)
  end
end

local Desktop = {}
Desktop.__index = Desktop

function Desktop.new(screen)
  return setmetatable({
    screen = screen,
    windows = {},
    focused = nil,
    nextId = 1,
    apps = {},
    api = nil,
    drag = nil
  }, Desktop)
end

function Desktop:context(window)
  return {
    x = window.x + 1,
    y = window.y + 1,
    w = window.w - 2,
    h = window.h - 2,
    screen = self.screen,
    window = window,
    desktop = self,
    api = self.api
  }
end

function Desktop:open(name, args)
  local definition = self.apps[name]
  if not definition then return nil end
  if definition.singleton then
    for _, window in ipairs(self.windows) do
      if window.definition.name == name then
        self:focus(window.id)
        return window
      end
    end
  end
  local width = math.min(definition.width or 40, self.screen.w)
  local height = math.min(definition.height or 12, self.screen.h - 1)
  if width < 4 or height < 3 then return nil end
  local offset = #self.windows % 6
  local maxX = math.max(1, self.screen.w - width)
  local maxY = math.max(2, self.screen.h - height + 1)
  local x = clamp(2 + offset * 2, 1, maxX)
  local y = clamp(2 + offset, 2, maxY)
  local window = {
    id = self.nextId,
    definition = definition,
    x = x,
    y = y,
    w = width,
    h = height
  }
  self.nextId = self.nextId + 1
  window.app = definition.create(self.api, args or {}) or {}
  table.insert(self.windows, window)
  self:focus(window.id)
  if self.api and self.api.playSound then self.api.playSound("open") end
  return window
end

function Desktop:focus(id)
  for index, window in ipairs(self.windows) do
    if window.id == id then
      table.remove(self.windows, index)
      table.insert(self.windows, window)
      self.focused = id
      return
    end
  end
end

function Desktop:close(id)
  for index, window in ipairs(self.windows) do
    if window.id == id then
      if window.app.close then pcall(window.app.close, window.app) end
      table.remove(self.windows, index)
      self.focused = #self.windows > 0 and self.windows[#self.windows].id or nil
      self.drag = nil
      if self.api and self.api.playSound then self.api.playSound("close") end
      return
    end
  end
end

function Desktop:focusedWindow()
  for _, window in ipairs(self.windows) do
    if window.id == self.focused then return window end
  end
  if #self.windows > 0 then return self.windows[#self.windows] end
  return nil
end

function Desktop:cycle()
  if #self.windows < 2 then return end
  local focusedIndex = #self.windows
  for index, window in ipairs(self.windows) do
    if window.id == self.focused then
      focusedIndex = index
      break
    end
  end
  local nextIndex = focusedIndex % #self.windows + 1
  self:focus(self.windows[nextIndex].id)
end

function Desktop:render()
  self.screen:clear(theme.bg)
  if #self.windows == 0 then
    local title = "BlueOS"
    local hint = "F1 opens the application launcher"
    self.screen:put(math.max(1, math.floor((self.screen.w - #title) / 2)), 4, title, C.cyan, C.black)
    self.screen:put(math.max(1, math.floor((self.screen.w - #hint) / 2)), 5, hint, C.lightGray, C.black)
  end
  for _, window in ipairs(self.windows) do
    local active = window.id == self.focused
    self.screen:box(
      window.x,
      window.y,
      window.w,
      window.h,
      window.definition.title,
      {fg = active and C.white or C.lightGray, bg = active and C.blue or C.gray}
    )
    if window.w > 5 then self.screen:put(window.x + window.w - 2, window.y, "x", C.white, C.red) end
    if window.app.render and window.w > 2 and window.h > 2 then
      local context = self:context(window)
      local ok, err = pcall(function() window.app:render(context) end)
      if not ok then
        self.screen:put(context.x, context.y, ("Error: %s"):format(tostring(err)), C.red, C.black)
      end
    end
  end
end

function Desktop:key(keyCode)
  local window = self:focusedWindow()
  if window and window.app.key then
    local ok, handled = pcall(function() return window.app:key(self:context(window), keyCode) end)
    if not ok then
      if self.api.playSound then self.api.playSound("error") end
      self.api.notify("App error: " .. tostring(handled))
      return true
    end
    if handled then return true end
  end
  if keyCode == keys.f1 then
    self:open("launcher")
    return true
  elseif keyCode == keys.tab then
    self:cycle()
    return true
  elseif keyCode == keys.esc and window then
    self:close(window.id)
    return true
  end
  return false
end

function Desktop:char(char)
  local window = self:focusedWindow()
  if window and window.app.char then
    local ok, err = pcall(function() window.app:char(self:context(window), char) end)
    if not ok then self.api.notify("App error: " .. tostring(err)) end
    return true
  end
  return false
end

function Desktop:httpEvent(event, url, payload, response)
  for _, window in ipairs(self.windows) do
    if window.app.httpEvent then
      window.app:httpEvent(self:context(window), event, url, payload, response)
    end
  end
end

function Desktop:modemEvent(event, side, channel, replyChannel, message, distance)
  for _, window in ipairs(self.windows) do
    if window.app.modemEvent then
      window.app:modemEvent(self:context(window), event, side, channel, replyChannel, message, distance)
    end
  end
end

function Desktop:mouse(action, button, x, y)
  if action == "click" and y == 1 and x >= 2 and x <= 8 then
    self:open("launcher")
    return true
  end
  if action == "click" then
    for index = #self.windows, 1, -1 do
      local window = self.windows[index]
      if x >= window.x and x < window.x + window.w and y >= window.y and y < window.y + window.h then
        self:focus(window.id)
        if y == window.y and x == window.x + window.w - 2 then
          self:close(window.id)
          return true
        elseif y == window.y then
          self.drag = {id = window.id, dx = x - window.x, dy = y - window.y}
          return true
        end
        local context = self:context(window)
        if window.app.mouse then
          pcall(function() window.app:mouse(context, action, button, x, y) end)
        end
        return true
      end
    end
    return false
  elseif action == "drag" and self.drag then
    for _, window in ipairs(self.windows) do
      if window.id == self.drag.id then
        window.x = clamp(x - self.drag.dx, 0, math.max(0, self.screen.w - 2))
        window.y = clamp(y - self.drag.dy, 2, math.max(2, self.screen.h - 1))
        return true
      end
    end
  elseif action == "up" then
    self.drag = nil
  end
  local window = self:focusedWindow()
  if window and window.app.mouse then
    pcall(function() window.app:mouse(self:context(window), action, button, x, y) end)
    return true
  end
  return false
end

return {
  Screen = Screen,
  Desktop = Desktop,
  C = C,
  theme = theme,
  keys = keys,
  clamp = clamp,
  trim = trim,
  wrap = wrap
}

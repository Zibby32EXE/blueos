local function splitLines(text)
  local lines = {}
  for line in (text .. "\n"):gmatch("(.-)\n") do
    table.insert(lines, line)
  end
  if #lines == 0 then lines = {''} end
  return lines
end

local function readFile(path)
  if not fs.exists(path) then return {''} end
  local ok, file = pcall(fs.open, path, "r")
  if not ok or not file then return {''} end
  local text = file.read("*a")
  file.close()
  return splitLines((text:gsub("\r\n", "\n")))
end

local app = {
  name = "editor",
  title = "Editor",
  description = "Edit plain text files",
  width = 50,
  height = 16,
  singleton = false
}

function app.create(api, args)
  if not fs.exists("/blueos/data") then fs.makeDir("/blueos/data") end
  local path = args.path or "/blueos/data/note.txt"
  return setmetatable({
    path = path,
    lines = readFile(path),
    row = 1,
    col = 1,
    top = 1,
    left = 0
  }, {__index = app})
end

function app:save(context)
  local ok, file = pcall(fs.open, self.path, "w")
  if not ok or not file then
    context.api.notify("Cannot save " .. self.path)
    return false
  end
  file.write(table.concat(self.lines, "\n"))
  file.close()
  context.api.notify("Saved " .. self.path)
  return true
end

function app:render(context)
  local C = context.api.ui.C
  local visible = math.max(1, context.h - 1)
  if self.row < self.top then self.top = self.row end
  if self.row >= self.top + visible then self.top = self.row - visible + 1 end
  if self.col - 1 < self.left then self.left = self.col - 1 end
  if self.col - 1 >= self.left + context.w then self.left = self.col - context.w end
  for row = 1, visible do
    local index = self.top + row - 1
    local line = self.lines[index] or ""
    local visibleLine = line:sub(self.left + 1, self.left + context.w)
    context.screen:put(context.x, context.y + row - 1, visibleLine, C.white, C.black)
  end
  local cursorY = context.y + self.row - self.top
  local cursorX = context.x + self.col - 1 - self.left
  if cursorY >= context.y and cursorY < context.y + visible and cursorX >= context.x and cursorX < context.x + context.w then
    context.screen:put(cursorX, cursorY, "_", C.yellow, C.black)
  end
  context.screen:put(context.x, context.y + context.h - 1, self.path .. "  F2 save", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  local line = self.lines[self.row]
  if keyCode == keys.f2 then
    return self:save(context)
  elseif keyCode == keys.backspace then
    if self.col > 1 then
      self.lines[self.row] = line:sub(1, self.col - 2) .. line:sub(self.col)
      self.col = self.col - 1
    elseif self.row > 1 then
      local previous = self.lines[self.row - 1]
      self.lines[self.row - 1] = previous .. line
      table.remove(self.lines, self.row)
      self.row = self.row - 1
      self.col = #previous + 1
    end
    return true
  elseif keyCode == keys.enter then
    self.lines[self.row] = line:sub(1, self.col - 1)
    table.insert(self.lines, self.row + 1, line:sub(self.col))
    self.row = self.row + 1
    self.col = 1
    return true
  elseif keyCode == keys.tab then
    self.lines[self.row] = line:sub(1, self.col - 1) .. "  " .. line:sub(self.col)
    self.col = self.col + 2
    return true
  elseif keyCode == keys.up then
    self.row = math.max(1, self.row - 1)
    self.col = math.min(self.col, #self.lines[self.row] + 1)
    return true
  elseif keyCode == keys.down then
    self.row = math.min(#self.lines, self.row + 1)
    self.col = math.min(self.col, #self.lines[self.row] + 1)
    return true
  elseif keyCode == keys.left then
    if self.col > 1 then
      self.col = self.col - 1
    elseif self.row > 1 then
      self.row = self.row - 1
      self.col = #self.lines[self.row] + 1
    end
    return true
  elseif keyCode == keys.right then
    if self.col <= #line then
      self.col = self.col + 1
    elseif self.row < #self.lines then
      self.row = self.row + 1
      self.col = 1
    end
    return true
  end
  return false
end

function app:char(context, char)
  if char < " " or char == "\127" then return false end
  local line = self.lines[self.row]
  self.lines[self.row] = line:sub(1, self.col - 1) .. char .. line:sub(self.col)
  self.col = self.col + 1
  return true
end

function app:mouse(context, action, button, x, y)
  if action ~= "click" then return end
  local row = y - context.y + self.top
  local visible = math.max(1, context.h - 1)
  if y >= context.y and y < context.y + visible and self.lines[row] then
    self.row = row
    self.col = math.min(#self.lines[row] + 1, x - context.x + self.left + 1)
  end
end

return app

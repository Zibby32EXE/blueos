local keywords = {
  ["and"] = true,
  ["break"] = true,
  ["do"] = true,
  ["else"] = true,
  ["elseif"] = true,
  ["end"] = true,
  ["false"] = true,
  ["for"] = true,
  ["function"] = true,
  ["if"] = true,
  ["in"] = true,
  ["local"] = true,
  ["nil"] = true,
  ["not"] = true,
  ["or"] = true,
  ["repeat"] = true,
  ["return"] = true,
  ["then"] = true,
  ["true"] = true,
  ["until"] = true,
  ["while"] = true
}

local function copyLines(lines)
  local copy = {}
  for index, line in ipairs(lines) do copy[index] = line end
  return copy
end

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

local function colorRange(foreground, first, last, color)
  for index = first, last do
    foreground = foreground:sub(1, index - 1) .. color .. foreground:sub(index + 1)
  end
  return foreground
end

local function highlight(line)
  local foreground = string.rep("0", #line)
  local index = 1
  while index <= #line do
    local char = line:sub(index, index)
    if char == "-" and line:sub(index + 1, index + 1) == "-" then
      foreground = colorRange(foreground, index, #line, "8")
      break
    elseif char == "\"" or char == "'" then
      local quote = char
      local nextIndex = index + 1
      while nextIndex <= #line do
        if line:sub(nextIndex, nextIndex) == quote then
          nextIndex = nextIndex + 1
          break
        end
        nextIndex = nextIndex + 1
      end
      foreground = colorRange(foreground, index, math.min(nextIndex, #line), "4")
      index = nextIndex
    elseif char:match("%d") then
      local nextIndex = index + 1
      while nextIndex <= #line and line:sub(nextIndex, nextIndex):match("[%d%.]") do
        nextIndex = nextIndex + 1
      end
      foreground = colorRange(foreground, index, nextIndex - 1, "9")
      index = nextIndex
    elseif char:match("[%a_]") then
      local nextIndex = index + 1
      while nextIndex <= #line and line:sub(nextIndex, nextIndex):match("[%w_]") do
        nextIndex = nextIndex + 1
      end
      if keywords[line:sub(index, nextIndex - 1)] then
        foreground = colorRange(foreground, index, nextIndex - 1, "a")
      end
      index = nextIndex
    else
      index = index + 1
    end
  end
  return foreground, string.rep("f", #line)
end

local app = {
  name = "editor",
  title = "Advanced Editor",
  description = "Edit Lua with highlighting",
  width = 54,
  height = 17,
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
    left = 0,
    undo = {},
    redo = {},
    searching = false,
    searchInput = "",
    status = "Ready"
  }, {__index = app})
end

function app:snapshot()
  table.insert(self.undo, {lines = copyLines(self.lines), row = self.row, col = self.col})
  if #self.undo > 50 then table.remove(self.undo, 1) end
  self.redo = {}
end

function app:currentSnapshot()
  return {lines = copyLines(self.lines), row = self.row, col = self.col}
end

function app:restore(snapshot)
  self.lines = copyLines(snapshot.lines)
  self.row = math.min(snapshot.row, #self.lines)
  self.col = math.min(snapshot.col, #self.lines[self.row] + 1)
end

function app:undo()
  if #self.undo == 0 then
    self.status = "Nothing to undo"
    return
  end
  table.insert(self.redo, self:currentSnapshot())
  self:restore(table.remove(self.undo))
  self.status = "Undo"
end

function app:redo()
  if #self.redo == 0 then
    self.status = "Nothing to redo"
    return
  end
  table.insert(self.undo, self:currentSnapshot())
  self:restore(table.remove(self.redo))
  self.status = "Redo"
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

function app:performSearch()
  local query = self.searchInput
  self.searching = false
  if query == "" then return end
  for offset = 0, #self.lines - 1 do
    local row = (self.row - 1 + offset) % #self.lines + 1
    local from = row == self.row and self.col + 1 or 1
    local index = self.lines[row]:find(query, from, true)
    if index then
      self.row = row
      self.col = index
      self.status = "Found " .. query
      return
    end
  end
  self.status = "Not found: " .. query
end

function app:render(context)
  local C = context.api.ui.C
  local visible = math.max(1, context.h - 2)
  local textX = context.x + 4
  local textWidth = math.max(1, context.w - 4)
  if self.row < self.top then self.top = self.row end
  if self.row >= self.top + visible then self.top = self.row - visible + 1 end
  if self.col - 1 < self.left then self.left = self.col - 1 end
  if self.col - 1 >= self.left + textWidth then self.left = self.col - textWidth end
  for row = 1, visible do
    local index = self.top + row - 1
    local line = self.lines[index] or ""
    context.screen:put(context.x, context.y + row - 1, string.format("%3d ", index), C.gray, C.black)
    local visibleLine = line:sub(self.left + 1, self.left + textWidth)
    if visibleLine ~= "" then
      local foreground, background = highlight(line)
      context.screen:putBlit(
        textX,
        context.y + row - 1,
        visibleLine,
        foreground:sub(self.left + 1, self.left + textWidth),
        background:sub(self.left + 1, self.left + textWidth)
      )
    end
  end
  local cursorY = context.y + self.row - self.top
  local cursorX = textX + self.col - 1 - self.left
  if cursorY >= context.y and cursorY < context.y + visible and cursorX >= textX and cursorX < textX + textWidth then
    context.screen:put(cursorX, cursorY, "_", C.yellow, C.black)
  end
  context.screen:put(context.x, context.y + context.h - 2, (self.path .. "  " .. self.row .. ":" .. self.col):sub(1, context.w), C.lightGray, C.black)
  local help = self.searching and ("> " .. self.searchInput .. "  Enter find  Esc cancel") or (self.status .. "  F2 save  F3 find  F4 undo  F5 redo")
  context.screen:put(context.x, context.y + context.h - 1, help:sub(1, context.w), C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if self.searching then
    if keyCode == keys.esc then
      self.searching = false
      self.status = "Search cancelled"
    elseif keyCode == keys.enter then
      self:performSearch()
    elseif keyCode == keys.backspace then
      self.searchInput = self.searchInput:sub(1, #self.searchInput - 1)
    end
    return true
  end
  local line = self.lines[self.row]
  if keyCode == keys.f2 then
    return self:save(context)
  elseif keyCode == keys.f3 then
    self.searching = true
    self.searchInput = ""
    return true
  elseif keyCode == keys.f4 or keyCode == 62 then
    self:undo()
    return true
  elseif keyCode == keys.f5 or keyCode == 63 then
    self:redo()
    return true
  elseif keyCode == keys.backspace then
    self:snapshot()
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
    self:snapshot()
    self.lines[self.row] = line:sub(1, self.col - 1)
    table.insert(self.lines, self.row + 1, line:sub(self.col))
    self.row = self.row + 1
    self.col = 1
    return true
  elseif keyCode == keys.tab then
    self:snapshot()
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
  if self.searching then
    if char >= " " and char ~= "\127" and #self.searchInput < 100 then self.searchInput = self.searchInput .. char end
    return true
  end
  if char < " " or char == "\127" then return false end
  self:snapshot()
  local line = self.lines[self.row]
  self.lines[self.row] = line:sub(1, self.col - 1) .. char .. line:sub(self.col)
  self.col = self.col + 1
  return true
end

function app:mouse(context, action, button, x, y)
  if action ~= "click" then return end
  local visible = math.max(1, context.h - 2)
  local textX = context.x + 4
  local row = y - context.y + self.top
  if y >= context.y and y < context.y + visible and self.lines[row] then
    self.row = row
    self.col = math.max(1, math.min(#self.lines[row] + 1, x - textX + self.left + 1))
  end
end

return app

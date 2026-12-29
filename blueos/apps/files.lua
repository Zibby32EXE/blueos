local function join(directory, name)
  if directory == "/" then return "/" .. name end
  return directory .. "/" .. name
end

local function isDirectory(path)
  local ok, result = pcall(fs.isDir, path)
  return ok and result
end

local app = {
  name = "files",
  title = "Files",
  description = "Browse computer files",
  width = 46,
  height = 16,
  singleton = true
}

function app.create(api, args)
  if not fs.exists("/blueos/data") then fs.makeDir("/blueos/data") end
  local self = setmetatable({
    dir = args.dir or "/blueos/data",
    entries = {},
    selected = 1,
    top = 1
  }, {__index = app})
  self:refresh()
  return self
end

function app:refresh()
  self.entries = fs.list(self.dir) or {}
  table.sort(self.entries, function(a, b)
    local aDirectory = isDirectory(join(self.dir, a))
    local bDirectory = isDirectory(join(self.dir, b))
    if aDirectory ~= bDirectory then return aDirectory end
    return a < b
  end)
  self.selected = math.min(self.selected, math.max(1, #self.entries))
end

function app:parent()
  if self.dir == "/" then return end
  local parent = fs.getDir(self.dir)
  self.dir = parent == "" and "/" or parent
  self.selected = 1
  self.top = 1
  self:refresh()
end

function app:openSelected(context)
  local name = self.entries[self.selected]
  if not name then return end
  local path = join(self.dir, name)
  if isDirectory(path) then
    self.dir = path
    self.selected = 1
    self.top = 1
    self:refresh()
  else
    context.api.openApp("editor", {path = path})
  end
end

function app:render(context)
  local C = context.api.ui.C
  context.screen:put(context.x, context.y, self.dir, C.cyan, C.black)
  local visible = math.max(1, context.h - 2)
  if self.selected < self.top then self.top = self.selected end
  if self.selected >= self.top + visible then self.top = self.selected - visible + 1 end
  for row = 1, visible do
    local index = self.top + row - 1
    local name = self.entries[index]
    if name then
      local selected = index == self.selected
      local marker = isDirectory(join(self.dir, name)) and "[D] " or "[F] "
      context.screen:put(
        context.x,
        context.y + row,
        marker .. name,
        selected and C.yellow or C.white,
        selected and C.blue or C.black
      )
    end
  end
  context.screen:put(context.x, context.y + context.h - 1, "Enter open  Back parent  n new note", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.up then
    self.selected = math.max(1, self.selected - 1)
    return true
  elseif keyCode == keys.down then
    self.selected = math.min(math.max(1, #self.entries), self.selected + 1)
    return true
  elseif keyCode == keys.enter then
    self:openSelected(context)
    return true
  elseif keyCode == keys.backspace then
    self:parent()
    return true
  end
  return false
end

function app:char(context, char)
  if char ~= "n" then return false end
  local index = 1
  local path
  repeat
    path = join(self.dir, "note" .. tostring(index) .. ".txt")
    index = index + 1
  until not fs.exists(path)
  local file = fs.open(path, "w")
  if file then file.close() end
  context.api.openApp("editor", {path = path})
  return true
end

function app:mouse(context, action, button, x, y)
  if action ~= "click" then return end
  local row = y - context.y
  local visible = math.max(1, context.h - 2)
  if row >= 1 and row <= visible then
    self.selected = self.top + row - 1
    self:openSelected(context)
  end
end

return app

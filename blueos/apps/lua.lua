local app = {
  name = "lua",
  title = "Lua Console",
  description = "Evaluate Lua expressions",
  width = 50,
  height = 16,
  singleton = true
}

function app.create(api)
  return setmetatable({
    input = "",
    output = {},
    history = {},
    historyIndex = 1
  }, {__index = app})
end

function app:writeLine(line)
  table.insert(self.output, tostring(line))
  if #self.output > 100 then table.remove(self.output, 1) end
end

local function show(value)
  if type(value) == "table" and type(textutils) == "table" and type(textutils.serialize) == "function" then
    local ok, result = pcall(textutils.serialize, value)
    if ok then return result end
  end
  return tostring(value)
end

function app:evaluate(context)
  local input = self.input
  if input == "" then return end
  table.insert(self.history, input)
  self.historyIndex = #self.history + 1
  local loader = loadstring or load
  local chunk, err = loader("return " .. input)
  if not chunk then chunk, err = loader(input) end
  if not chunk then
    self:writeLine("Error: " .. tostring(err))
    self.input = ""
    return
  end
  local previousPrint = _G.print
  local printed = {}
  _G.print = function(...)
    local parts = {}
    for index = 1, select("#", ...) do
      parts[index] = tostring(select(index, ...))
    end
    table.insert(printed, table.concat(parts, "\t"))
  end
  local ok, result = pcall(chunk)
  _G.print = previousPrint
  self:writeLine("> " .. input)
  if not ok then
    self:writeLine("Error: " .. tostring(result))
  elseif #printed > 0 then
    for _, line in ipairs(printed) do self:writeLine(line) end
  elseif result ~= nil then
    self:writeLine(show(result))
  end
  self.input = ""
end

function app:render(context)
  local C = context.api.ui.C
  local visible = math.max(1, context.h - 2)
  local first = math.max(1, #self.output - visible + 1)
  for row = 1, visible do
    local line = self.output[first + row - 1]
    if line then context.screen:put(context.x, context.y + row - 1, line:sub(1, context.w), C.white, C.black) end
  end
  local inputRow = context.y + context.h - 2
  local shown = self.input
  if #shown > context.w - 2 then shown = shown:sub(-(context.w - 2)) end
  context.screen:put(context.x, inputRow, "> " .. shown, C.yellow, C.black)
  local cursorX = math.min(context.x + 2 + #shown, context.x + context.w - 1)
  context.screen:put(cursorX, inputRow, "_", C.white, C.black)
  context.screen:put(context.x, context.y + context.h - 1, "Enter run  Up/Down history  F3 clear", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.enter then
    self:evaluate(context)
    return true
  elseif keyCode == keys.backspace then
    self.input = self.input:sub(1, #self.input - 1)
    return true
  elseif keyCode == keys.up then
    if self.historyIndex > 1 then
      self.historyIndex = self.historyIndex - 1
      self.input = self.history[self.historyIndex]
    end
    return true
  elseif keyCode == keys.down then
    if self.historyIndex <= #self.history then
      self.historyIndex = self.historyIndex + 1
      self.input = self.historyIndex > #self.history and "" or self.history[self.historyIndex]
    end
    return true
  elseif keyCode == keys.f3 then
    self.output = {}
    return true
  end
  return false
end

function app:char(context, char)
  if char < " " or char == "\127" then return false end
  if #self.input < 200 then self.input = self.input .. char end
  return true
end

return app

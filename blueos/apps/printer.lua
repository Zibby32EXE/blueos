local app = {
  name = "printer",
  title = "Printer",
  description = "Print a BlueOS page",
  width = 48,
  height = 14,
  singleton = true
}

function app.create(api)
  return setmetatable({text = "Hello from BlueOS!"}, {__index = app})
end

function app:printPage(context)
  local printer = context.api.peripherals.printer
  if not printer then
    context.api.notify("Printer not found")
    return false
  end
  local ok, started = pcall(printer.newPage)
  if not ok or not started then
    context.api.notify("Printer needs ink and paper")
    return false
  end
  local writeOk, err = pcall(function()
    printer.setPageTitle("BlueOS Note")
    local width, height = printer.getPageSize()
    local lines = context.api.ui.wrap(self.text, width)
    for index = 1, math.min(#lines, height) do
      printer.setCursorPos(1, index)
      printer.write(lines[index])
    end
  end)
  if not writeOk then
    pcall(printer.endPage)
    context.api.notify("Print failed: " .. tostring(err))
    return false
  end
  local ended, result = pcall(printer.endPage)
  if not ended or not result then
    context.api.notify("Cannot finish printed page")
    return false
  end
  context.api.notify("Page printed")
  return true
end

function app:render(context)
  local C = context.api.ui.C
  local printer = context.api.peripherals.printer
  local status = "Printer not found"
  if printer then
    local inkOk, ink = pcall(printer.getInkLevel)
    local paperOk, paper = pcall(printer.getPaperLevel)
    status = "Printer ready"
    if inkOk then status = status .. "  ink " .. tostring(ink) end
    if paperOk then status = status .. "  paper " .. tostring(paper) end
  end
  context.screen:put(context.x, context.y, status, printer and C.green or C.red, C.black)
  context.screen:put(context.x, context.y + 1, "Page title: BlueOS Note", C.lightGray, C.black)
  local inputRow = context.y + context.h - 3
  local shown = self.text
  if #shown > context.w - 2 then shown = shown:sub(-(context.w - 2)) end
  context.screen:put(context.x, inputRow, "> " .. shown, C.yellow, C.black)
  context.screen:put(context.x + 2 + #shown, inputRow, "_", C.white, C.black)
  context.screen:put(context.x, context.y + context.h - 2, "Edit the note, then print it.", C.white, C.black)
  context.screen:put(context.x, context.y + context.h - 1, "Enter print  Esc close", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.enter or keyCode == keys.f2 then
    return self:printPage(context)
  elseif keyCode == keys.backspace then
    self.text = self.text:sub(1, #self.text - 1)
    return true
  end
  return false
end

function app:char(context, char)
  if char < " " or char == "\127" then return false end
  if #self.text < 200 then self.text = self.text .. char end
  return true
end

return app

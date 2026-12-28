local app = {
  name = "chat",
  title = "BlueNet Chat",
  description = "Message nearby BlueOS peers",
  width = 50,
  height = 16,
  singleton = true
}

function app.create(api)
  return setmetatable({input = ""}, {__index = app})
end

function app:render(context)
  local C = context.api.ui.C
  local network = context.api.network
  local peers = network:peersList()
  context.screen:put(
    context.x,
    context.y,
    ("Network %s  peers %d  channel %d"):format(network:status(), #peers, context.api.networkChannel),
    network:status() == "online" and C.green or C.red,
    C.black
  )
  local visible = math.max(1, context.h - 3)
  local first = math.max(1, #network.inbox - visible + 1)
  local row = 1
  for index = first, #network.inbox do
    local message = network.inbox[index]
    local line = string.format("%s: %s", message.from, message.text)
    context.screen:put(context.x, context.y + row, line:sub(1, context.w), C.white, C.black)
    row = row + 1
  end
  local inputRow = context.y + context.h - 2
  local shown = self.input
  if #shown > context.w - 2 then shown = shown:sub(-(context.w - 2)) end
  context.screen:put(context.x, inputRow, "> " .. shown, C.yellow, C.black)
  context.screen:put(context.x + 2 + #shown, inputRow, "_", C.white, C.black)
  context.screen:put(context.x, context.y + context.h - 1, "Enter send  F3 beep  Esc close", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.enter then
    if self.input == "" then return true end
    if context.api.network:chat(self.input) then
      self.input = ""
    else
      context.api.notify("No modem available")
    end
    return true
  elseif keyCode == keys.backspace then
    self.input = self.input:sub(1, #self.input - 1)
    return true
  elseif keyCode == keys.f3 then
    if not context.api.network:beep() then context.api.notify("No modem available") end
    return true
  end
  return false
end

function app:char(context, char)
  if char < " " or char == "\127" then return false end
  if #self.input < 120 then self.input = self.input .. char end
  return true
end

return app

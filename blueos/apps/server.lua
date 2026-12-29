local CHANNEL = 7728

local app = {
  name = "server",
  title = "BlueNet Server",
  description = "Host server discovery",
  width = 46,
  height = 14,
  singleton = true
}

function app.create(api)
  local self = setmetatable({active = false, last = "Not started"}, {__index = app})
  self:start(api)
  return self
end

function app:start(api)
  self.active = false
  self.modems = api.peripherals.modems
  for _, modem in ipairs(self.modems) do
    if pcall(modem.open, CHANNEL) then self.active = true end
  end
  self.last = self.active and ("Listening on channel " .. CHANNEL) or "No modem available"
end

function app:close()
  for _, modem in ipairs(self.modems or {}) do
    pcall(modem.close, CHANNEL)
  end
  self.active = false
end

function app:ping(api)
  local sent = false
  for _, modem in ipairs(api.peripherals.modems) do
    if pcall(modem.transmit, CHANNEL, CHANNEL, {
      kind = "server_ping",
      fromId = os.getComputerID(),
      label = os.getComputerLabel() or "server"
    }) then
      sent = true
    end
  end
  self.last = sent and "Ping sent" or "No modem available"
end

function app:modemEvent(context, event, side, channel, replyChannel, message, distance)
  if channel ~= CHANNEL or type(message) ~= "table" then return end
  if message.kind == "server_ping" and message.fromId ~= os.getComputerID() then
    local ok, modem = pcall(peripheral.wrap, side)
    if ok then
      pcall(modem.transmit, CHANNEL, replyChannel, {
        kind = "server_pong",
        fromId = os.getComputerID(),
        label = os.getComputerLabel() or "server"
      })
    end
    self.last = "Ping from computer " .. tostring(message.fromId)
  elseif message.kind == "server_pong" then
    self.last = "Pong from computer " .. tostring(message.fromId)
  end
end

function app:render(context)
  local C = context.api.ui.C
  context.screen:put(context.x, context.y, self.active and "Server active" or "Server inactive", self.active and C.green or C.red, C.black)
  context.screen:put(context.x, context.y + 1, "BlueNet discovery channel " .. CHANNEL, C.lightGray, C.black)
  context.screen:put(context.x, context.y + 2, self.last:sub(1, context.w), C.white, C.black)
  context.screen:put(context.x, context.y + context.h - 2, "F2 sends a discovery ping", C.lightGray, C.black)
  context.screen:put(context.x, context.y + context.h - 1, "Esc closes and stops the server", C.lightGray, C.black)
end

function app:key(context, keyCode)
  if keyCode == context.api.ui.keys.f2 then
    self:ping(context.api)
    return true
  end
  return false
end

return app

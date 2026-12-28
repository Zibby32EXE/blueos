local CHANNEL = 7729

local app = {
  name = "turtle",
  title = "Turtle Control",
  description = "Control BlueNet turtle agents",
  width = 48,
  height = 15,
  singleton = true
}

function app.create(api)
  local self = setmetatable({
    active = false,
    modems = {},
    peers = {},
    target = nil,
    targetIndex = 0,
    last = "Starting"
  }, {__index = app})
  self:start(api)
  return self
end

function app:start(api)
  self.modems = api.peripherals.modems
  self.active = false
  for _, modem in ipairs(self.modems) do
    if pcall(modem.open, CHANNEL) then self.active = true end
  end
  self.last = self.active and ("Listening on channel " .. CHANNEL) or "No modem available"
  self:ping(api)
end

function app:close()
  for _, modem in ipairs(self.modems) do
    pcall(modem.close, CHANNEL)
  end
  self.active = false
end

function app:ping(api)
  local sent = false
  for _, modem in ipairs(api.peripherals.modems) do
    if pcall(modem.transmit, CHANNEL, CHANNEL, {kind = "turtle_ping", fromId = os.getComputerID()}) then sent = true end
  end
  self.last = sent and "Discovery ping sent" or "No modem available"
end

function app:modemEvent(context, event, side, channel, replyChannel, message, distance)
  if channel ~= CHANNEL or type(message) ~= "table" then return end
  if message.kind == "turtle_hello" and message.fromId ~= os.getComputerID() then
    self.peers[message.fromId] = {
      id = message.fromId,
      label = tostring(message.label or ("turtle-" .. tostring(message.fromId)))
    }
    self.last = "Turtle online: " .. self.peers[message.fromId].label
  elseif message.kind == "turtle_result" then
    local status = message.ok and "OK" or ("Error: " .. tostring(message.error or "failed"))
    self.last = tostring(message.command or "command") .. ": " .. status
  end
end

function app:cycleTarget()
  local peers = {}
  for _, peer in pairs(self.peers) do table.insert(peers, peer) end
  table.sort(peers, function(a, b) return a.id < b.id end)
  self.targetIndex = (self.targetIndex + 1) % (#peers + 1)
  if self.targetIndex == 0 then
    self.target = nil
    self.last = "Target: all turtles"
  else
    self.target = peers[self.targetIndex].id
    self.last = "Target: " .. peers[self.targetIndex].label
  end
end

function app:command(api, name)
  local sent = false
  for _, modem in ipairs(api.peripherals.modems) do
    local message = {kind = "turtle_command", command = name, fromId = os.getComputerID()}
    if self.target ~= nil then message.target = self.target end
    if pcall(modem.transmit, CHANNEL, CHANNEL, message) then sent = true end
  end
  self.last = sent and ("Sent " .. name) or "No modem available"
end

function app:render(context)
  local C = context.api.ui.C
  context.screen:put(context.x, context.y, self.active and "Turtle network active" or "Turtle network inactive", self.active and C.green or C.red, C.black)
  context.screen:put(context.x, context.y + 1, "Discovered turtles: " .. tostring(#self.peers), C.lightGray, C.black)
  context.screen:put(context.x, context.y + 2, self.last:sub(1, context.w), C.white, C.black)
  context.screen:put(context.x, context.y + context.h - 3, "Arrows move/turn  F4 target", C.lightGray, C.black)
  context.screen:put(context.x, context.y + context.h - 2, "F2 dig  F3 place", C.lightGray, C.black)
  context.screen:put(context.x, context.y + context.h - 1, "Esc close", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.up then
    self:command(context.api, "forward")
    return true
  elseif keyCode == keys.down then
    self:command(context.api, "back")
    return true
  elseif keyCode == keys.left then
    self:command(context.api, "turnLeft")
    return true
  elseif keyCode == keys.right then
    self:command(context.api, "turnRight")
    return true
  elseif keyCode == keys.f2 then
    self:command(context.api, "dig")
    return true
  elseif keyCode == keys.f3 then
    self:command(context.api, "place")
    return true
  elseif keyCode == keys.f4 then
    self:cycleTarget()
    return true
  end
  return false
end

return app

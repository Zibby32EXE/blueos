local Network = {}
Network.__index = Network

Network.CHANNEL = 7727
Network.PROTOCOL = "blueos/1"

function Network.new()
  return setmetatable({
    modems = {},
    inbox = {},
    peers = {},
    api = nil
  }, Network)
end

function Network:start(state)
  self:stop()
  self.modems = state.modems or {}
  for _, modem in ipairs(self.modems) do
    pcall(modem.open, Network.CHANNEL)
  end
  self:send({kind = "hello"})
end

function Network:stop()
  for _, modem in ipairs(self.modems) do
    pcall(modem.closeAll)
  end
  self.modems = {}
end

function Network:send(message)
  if #self.modems == 0 then return false end
  message.protocol = Network.PROTOCOL
  message.fromId = os.getComputerID()
  message.fromLabel = os.getComputerLabel() or ("computer-" .. tostring(message.fromId))
  message.sent = os.time()
  local sent = false
  for _, modem in ipairs(self.modems) do
    if pcall(modem.transmit, Network.CHANNEL, Network.CHANNEL, message) then sent = true end
  end
  return sent
end

function Network:remember(message)
  if type(message.fromId) ~= "number" then return end
  self.peers[message.fromId] = {
    id = message.fromId,
    label = tostring(message.fromLabel or ("computer-" .. tostring(message.fromId))),
    last = os.time()
  }
end

function Network:handle(side, channel, replyChannel, message, distance)
  if channel ~= Network.CHANNEL then return false end
  if type(message) ~= "table" or message.protocol ~= Network.PROTOCOL then return false end
  if message.fromId == os.getComputerID() then return true end
  local known = self.peers[message.fromId] ~= nil
  self:remember(message)
  if message.kind == "hello" then
    if not known then self:send({kind = "welcome", to = message.fromId}) end
  elseif message.kind == "chat" then
    local text = tostring(message.text or ""):sub(1, 140)
    if text ~= "" then
      table.insert(self.inbox, {
        from = tostring(message.fromLabel or ("computer-" .. tostring(message.fromId))),
        text = text,
        time = os.time()
      })
      if #self.inbox > 50 then table.remove(self.inbox, 1) end
      if self.api and self.api.config.networkNotifications then
        self.api.notify("Message from " .. tostring(message.fromLabel or message.fromId))
      end
    end
  elseif message.kind == "beep" then
    if self.api and self.api.config.networkBeep then
      self.api.playNote("harp", 0.5, 12)
    end
  end
  return true
end

function Network:chat(text)
  text = tostring(text):sub(1, 140)
  if text == "" then return false end
  return self:send({kind = "chat", text = text})
end

function Network:beep()
  return self:send({kind = "beep"})
end

function Network:peersList()
  local now = os.time()
  for id, peer in pairs(self.peers) do
    if now - peer.last > 120 then self.peers[id] = nil end
  end
  local list = {}
  for _, peer in pairs(self.peers) do
    table.insert(list, peer)
  end
  table.sort(list, function(a, b)
    if a.label == b.label then return a.id < b.id end
    return a.label < b.label
  end)
  return list
end

function Network:status()
  if #self.modems > 0 then return "online" end
  return "offline"
end

return Network

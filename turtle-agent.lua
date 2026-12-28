local CHANNEL = 7729

if type(turtle) ~= "table" then
  print("Turtle agent must run on a turtle computer")
  return
end

local modemName = peripheral.find("modem")
if not modemName then
  print("Turtle agent needs a modem")
  return
end

local modem = peripheral.wrap(modemName)
modem.open(CHANNEL)

local commands = {
  forward = turtle.forward,
  back = turtle.back,
  turnLeft = turtle.turnLeft,
  turnRight = turtle.turnRight,
  dig = turtle.dig,
  place = turtle.place,
  up = turtle.up,
  down = turtle.down
}

print("BlueOS turtle agent online on channel " .. tostring(CHANNEL))

while true do
  local event, side, channel, replyChannel, message, distance = os.pullEvent("modem_message")
  if channel == CHANNEL and type(message) == "table" then
    if message.kind == "turtle_ping" and message.fromId ~= os.getComputerID() then
      modem.transmit(CHANNEL, replyChannel, {
        kind = "turtle_hello",
        fromId = os.getComputerID(),
        label = os.getComputerLabel() or "turtle"
      })
    elseif message.kind == "turtle_command" and (message.target == nil or message.target == os.getComputerID()) then
      local action = commands[message.command]
      if not action then
        modem.transmit(CHANNEL, replyChannel, {
          kind = "turtle_result",
          fromId = os.getComputerID(),
          command = tostring(message.command),
          ok = false,
          error = "Unknown command"
        })
      else
        local ok, result = pcall(action)
        modem.transmit(CHANNEL, replyChannel, {
          kind = "turtle_result",
          fromId = os.getComputerID(),
          command = message.command,
          ok = ok and result ~= false,
          error = not ok and tostring(result) or nil
        })
      end
    end
  end
end

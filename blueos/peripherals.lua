local Peripherals = {}

local function wrap(name)
  local ok, target = pcall(peripheral.wrap, name)
  if ok then return target end
  return nil
end

function Peripherals.discover()
  local state = {
    monitors = {},
    printer = nil,
    speaker = nil,
    modems = {},
    names = {}
  }
  for _, name in ipairs(peripheral.getNames()) do
    table.insert(state.names, name)
    local ok, kind = pcall(peripheral.getType, name)
    if ok then
      if kind == "monitor" then
        local target = wrap(name)
        if target then table.insert(state.monitors, {name = name, target = target}) end
      elseif kind == "printer" and not state.printer then
        state.printer = wrap(name)
      elseif kind == "speaker" and not state.speaker then
        state.speaker = wrap(name)
      elseif kind == "modem" then
        local target = wrap(name)
        if target then table.insert(state.modems, target) end
      end
    end
  end
  return state
end

function Peripherals.targets(state, mirror)
  local targets = {term}
  if mirror then
    for _, monitor in ipairs(state.monitors) do
      table.insert(targets, monitor.target)
    end
  end
  return targets
end

function Peripherals.playBootChime(state)
  if not state.speaker then return false end
  return pcall(function()
    state.speaker.playNote("bell", 0.5, 12)
    state.speaker.playNote("chime", 0.35, 18)
  end)
end

function Peripherals.playNote(state, instrument, volume, pitch)
  if not state.speaker then return false, "Speaker not found" end
  local ok, result = pcall(state.speaker.playNote, instrument, volume, pitch)
  if not ok then return false, tostring(result) end
  if result == false then return false, "Speaker busy" end
  return true
end

return Peripherals

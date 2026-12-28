local instruments = {
  "harp",
  "basedrum",
  "snare",
  "hat",
  "bass",
  "flute",
  "bell",
  "guitar",
  "chime",
  "xylophone",
  "iron_xylophone",
  "cow_bell",
  "didgeridoo",
  "bit",
  "banjo",
  "pling"
}

local offsets = {0, 2, 4, 5, 7, 9, 11, 12}

local app = {
  name = "speaker",
  title = "Speaker Studio",
  description = "Play notes and sounds",
  width = 48,
  height = 13,
  singleton = true
}

function app.create(api)
  return setmetatable({
    instrument = 1,
    base = 12,
    volume = 0.7,
    last = "Ready"
  }, {__index = app})
end

function app:play(context, pitch)
  pitch = math.max(0, math.min(24, pitch))
  local ok, err = context.api.playNote(instruments[self.instrument], self.volume, pitch)
  if ok then
    self.last = string.format("%s pitch %d", instruments[self.instrument], pitch)
  else
    self.last = err
    context.api.notify(err)
  end
end

function app:render(context)
  local C = context.api.ui.C
  local speaker = context.api.peripherals.speaker
  context.screen:put(
    context.x,
    context.y,
    speaker and "Speaker ready" or "Speaker not found",
    speaker and C.green or C.red,
    C.black
  )
  context.screen:put(
    context.x,
    context.y + 1,
    string.format("Instrument %d/%d: %s", self.instrument, #instruments, instruments[self.instrument]),
    C.white,
    C.black
  )
  context.screen:put(
    context.x,
    context.y + 2,
    string.format("Base pitch %d  volume %.1f", self.base, self.volume),
    C.lightGray,
    C.black
  )
  local pads = {}
  for index, offset in ipairs(offsets) do
    table.insert(pads, string.format("%d:%d", index, offset))
  end
  context.screen:put(context.x, context.y + 3, table.concat(pads, " "), C.cyan, C.black)
  context.screen:put(context.x, context.y + 4, self.last, C.yellow, C.black)
  context.screen:put(context.x, context.y + context.h - 2, "Up/Down instrument  Left/Right pitch", C.lightGray, C.black)
  context.screen:put(context.x, context.y + context.h - 1, "1-8 play  Space play  F3 stop", C.lightGray, C.black)
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if keyCode == keys.up then
    self.instrument = self.instrument == 1 and #instruments or self.instrument - 1
    return true
  elseif keyCode == keys.down then
    self.instrument = self.instrument == #instruments and 1 or self.instrument + 1
    return true
  elseif keyCode == keys.left then
    self.base = math.max(0, self.base - 1)
    return true
  elseif keyCode == keys.right then
    self.base = math.min(24, self.base + 1)
    return true
  elseif keyCode == keys.f3 then
    local speaker = context.api.peripherals.speaker
    if speaker then pcall(speaker.stop) end
    self.last = "Stopped"
    return true
  elseif keyCode == 57 then
    self:play(context, self.base)
    return true
  end
  return false
end

function app:char(context, char)
  local index = tonumber(char)
  if index and index >= 1 and index <= #offsets then
    self:play(context, self.base + offsets[index])
    return true
  end
  return false
end

return app

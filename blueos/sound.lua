local Sound = {}

local effects = {
  open = {"harp", 0.25, 18},
  close = {"bass", 0.25, 6},
  notify = {"bell", 0.3, 12},
  error = {"snare", 0.3, 0}
}

function Sound.play(api, name)
  if not api.config.soundEffects then return false end
  local effect = effects[name]
  if not effect then return false end
  return api.playNote(effect[1], effect[2], effect[3])
end

return Sound

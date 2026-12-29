local Logo = {}

Logo.lines = {
  [[  ____  _     ___ _   _ ____  ]],
  [[ |  _ \| |   |_ _| \ | |  _ \ ]],
  [[ | |_) | |_   | ||  \| | |_) |]],
  [[ |  __/| __|  | || . ` |  __/ ]],
  [[ |_|    \__| |___|_|\_| |_|   ]]
}

function Logo.draw(screen, version, C)
  local width = 0
  for _, line in ipairs(Logo.lines) do width = math.max(width, #line) end
  local x = math.max(1, math.floor((screen.w - width) / 2))
  local y = math.max(1, math.floor((screen.h - 11) / 2))
  for index, line in ipairs(Logo.lines) do
    screen:put(x, y + index - 1, line, index % 2 == 0 and C.lightBlue or C.cyan, C.black)
  end
  local function center(text, row)
    screen:put(math.max(1, math.floor((screen.w - #text) / 2)), row, text, C.white, C.black)
  end
  center("BlueOS " .. version, y + #Logo.lines + 1)
  center("Graphical OS for CC: Tweaked", y + #Logo.lines + 2)
  center("Starting display and peripherals...", y + #Logo.lines + 4)
end

return Logo

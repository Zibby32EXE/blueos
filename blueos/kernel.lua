local ui = dofile("/blueos/ui.lua")
local peripheralService = dofile("/blueos/peripherals.lua")
local networkService = dofile("/blueos/network.lua")
local updaterService = dofile("/blueos/updater.lua")
local soundService = dofile("/blueos/sound.lua")

local configPath = "/blueos/data/settings.cfg"

if not fs.exists("/blueos/data") then fs.makeDir("/blueos/data") end

local function loadConfig()
  local config = {
    mirror = true,
    bootChime = true,
    networkNotifications = true,
    networkBeep = true,
    screensaver = true,
    soundEffects = true,
    updateUrl = updaterService.DEFAULT_FEED
  }
  if fs.exists(configPath) then
    for line in io.lines(configPath) do
      local key, value = line:match("^([%w_]+)=(.*)$")
      if key == "updateUrl" and value ~= "" then
        config.updateUrl = value
      elseif key and (value == "true" or value == "false") then
        config[key] = value == "true"
      end
    end
  end
  return config
end

local function saveConfig(config)
  local ok, file = pcall(fs.open, configPath, "w")
  if not ok or not file then return false end
  for _, key in ipairs({"mirror", "bootChime", "networkNotifications", "networkBeep", "screensaver", "soundEffects"}) do
    file.write(key .. "=" .. tostring(config[key]) .. "\n")
  end
  file.write("updateUrl=" .. tostring(config.updateUrl or updaterService.DEFAULT_FEED) .. "\n")
  file.close()
  return true
end

local function showBootScreen()
  local screen = ui.Screen.new({term})
  screen:clear(ui.theme.bg)
  screen:put(2, 3, "BlueOS 1.3.0", ui.C.cyan, ui.C.black)
  screen:put(2, 4, "Graphical OS for ComputerCraft: Tweaked", ui.C.white, ui.C.black)
  screen:put(2, 6, "Starting display and peripherals...", ui.C.lightGray, ui.C.black)
  screen:present()
  os.sleep(1)
end

showBootScreen()

local config = loadConfig()
local hardware = peripheralService.discover()
local screen = ui.Screen.new(peripheralService.targets(hardware, config.mirror))
local desktop = ui.Desktop.new(screen)
local network = networkService.new()
local appList = {}
local api = {
  ui = ui,
  config = config,
  version = "1.3.0",
  updater = updaterService,
  networkChannel = networkService.CHANNEL,
  network = network,
  peripherals = hardware,
  screen = screen,
  desktop = desktop,
  status = nil,
  statusUntil = 0
}

function api.playSound(name)
  return soundService.play(api, name)
end

function api.notify(message)
  api.status = tostring(message)
  api.statusUntil = os.time() + 3
  api.playSound("notify")
end

function api.playNote(instrument, volume, pitch)
  return peripheralService.playNote(api.peripherals, instrument, volume, pitch)
end

function api.openApp(name, args)
  return desktop:open(name, args)
end

function api.closeWindow(id)
  desktop:close(id)
end

function api.getApps()
  return appList
end

function api.setConfig(key, value)
  api.config[key] = value
  saveConfig(api.config)
end

function api.setMirror(value)
  api.config.mirror = value
  saveConfig(api.config)
  screen.targets = peripheralService.targets(api.peripherals, api.config.mirror)
end

function api.refreshPeripherals()
  api.peripherals = peripheralService.discover()
  screen.targets = peripheralService.targets(api.peripherals, api.config.mirror)
  network:start(api.peripherals)
end

local apps = {}
for _, name in ipairs({"about", "files", "editor", "chat", "printer", "speaker", "paint", "settings", "updater", "lua", "server", "turtle"}) do
  local definition = dofile("/blueos/apps/" .. name .. ".lua")
  apps[name] = definition
  table.insert(appList, definition)
end
apps.launcher = dofile("/blueos/apps/launcher.lua")

desktop.apps = apps
desktop.api = api
network.api = api
network:start(api.peripherals)

if config.bootChime then peripheralService.playBootChime(api.peripherals) end
desktop:open("about")

local function drawTopBar()
  screen:fill(1, 1, screen.w, 1, " ", ui.C.white, ui.C.blue)
  screen:put(2, 1, "BlueOS", ui.C.yellow, ui.C.blue)
  local indicatorX = 10
  local function indicator(char, available)
    if indicatorX <= screen.w - 8 then
      screen:put(indicatorX, 1, char, available and ui.C.green or ui.C.gray, ui.C.blue)
      indicatorX = indicatorX + 2
    end
  end
  indicator("M", #api.peripherals.monitors > 0)
  indicator("P", api.peripherals.printer ~= nil)
  indicator("S", api.peripherals.speaker ~= nil)
  indicator("N", #api.peripherals.modems > 0)
  local clock = os.date("%H:%M:%S")
  screen:put(math.max(1, screen.w - #clock - 1), 1, clock, ui.C.white, ui.C.blue)
  local statusWidth = screen.w - #clock - 2 - indicatorX
  if statusWidth > 0 then
    local message = api.status and os.time() < api.statusUntil and api.status or "F1 apps  Tab switch  Esc close"
    screen:put(indicatorX, 1, message:sub(1, statusWidth), ui.C.white, ui.C.blue)
  end
end

local idleLimit = 60
local lastInput = os.time()
local screensaverActive = false
local screensaverFrame = 0

local function noteInput()
  lastInput = os.time()
  if screensaverActive then
    screensaverActive = false
    screensaverFrame = 0
  end
end

local function renderScreensaver()
  screen:clear(ui.theme.bg)
  screensaverFrame = screensaverFrame + 1
  local colors = {ui.C.cyan, ui.C.lightBlue, ui.C.purple, ui.C.green}
  local color = colors[(screensaverFrame % #colors) + 1]
  local travel = math.max(1, screen.w - 12)
  local x = 2 + (screensaverFrame * 2) % travel
  local y = math.max(2, math.floor(screen.h / 2))
  screen:put(x, y, "BlueOS", color, ui.C.black)
  local hint = "screensaver"
  local hintX = math.max(1, math.floor((screen.w - #hint) / 2))
  screen:put(hintX, y + 1, hint, ui.C.lightGray, ui.C.black)
  screen:put(hintX, y + 2, string.rep(".", screensaverFrame % 4), ui.C.cyan, ui.C.black)
end

local clockTimer = os.startTimer(1)
local ticks = 0

while true do
  if screensaverActive then
    renderScreensaver()
  else
    desktop:render()
    drawTopBar()
  end
  screen:present()
  local event, p1, p2, p3, p4, p5 = os.pullEvent()
  if event == "key" or event == "char" or event == "mouse_click" or event == "mouse_drag" or event == "mouse_up" or event == "monitor_touch" then
    noteInput()
  end
  if event == "key" then
    desktop:key(p1)
  elseif event == "char" then
    desktop:char(p1)
  elseif event == "mouse_click" then
    desktop:mouse("click", p1, p2, p3)
  elseif event == "mouse_drag" then
    desktop:mouse("drag", p1, p2, p3)
  elseif event == "mouse_up" then
    desktop:mouse("up", p1, p2, p3)
  elseif event == "modem_message" then
    network:handle(p1, p2, p3, p4, p5)
    desktop:modemEvent("modem_message", p1, p2, p3, p4, p5)
  elseif event == "http_success" then
    desktop:httpEvent("http_success", p1, p2)
  elseif event == "http_failure" then
    desktop:httpEvent("http_failure", p1, p2, p3)
  elseif event == "peripheral_attach" or event == "peripheral_detach" then
    api.refreshPeripherals()
  elseif event == "monitor_resize" then
    screen.targets = peripheralService.targets(api.peripherals, api.config.mirror)
  elseif event == "monitor_touch" then
    desktop:mouse("click", p4 or 1, p2, p3)
  elseif event == "timer" and p1 == clockTimer then
    ticks = ticks + 1
    if not config.screensaver then
      screensaverActive = false
    elseif not screensaverActive and os.time() - lastInput >= idleLimit then
      screensaverActive = true
      screensaverFrame = 0
    end
    if ticks % 30 == 0 then network:send({kind = "hello"}) end
    if api.status and os.time() >= api.statusUntil then api.status = nil end
    clockTimer = os.startTimer(1)
  end
end

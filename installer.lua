local FEED = "https://raw.githubusercontent.com/Zibby32EXE/blueos/vibe/blueos-7e5d88/blueos-update.json"
local INSTALLER_VERSION = "1.4.0"
local MAX_MANIFEST_BYTES = 65536
local MAX_FILE_BYTES = 262144
local MAX_TOTAL_BYTES = 1048576

local function isDirectory(path)
  local ok, result = pcall(fs.isDir, path)
  return ok and result == true
end

local function ensureDirectory(directory)
  if directory == "" or directory == "/" or isDirectory(directory) then return true end
  local parent = fs.getDir(directory)
  if parent and parent ~= "" and parent ~= directory and not ensureDirectory(parent) then return false end
  local ok = pcall(fs.makeDir, directory)
  if not ok then return isDirectory(directory) end
  return isDirectory(directory)
end

local function readFile(path)
  if not fs.exists(path) then return nil end
  local ok, file = pcall(fs.open, path, "r")
  if not ok or not file then return nil end
  local readOk, content = pcall(file.read, "*a")
  pcall(file.close)
  if not readOk or type(content) ~= "string" then return nil end
  return content
end

local function writeFile(path, content)
  local directory = fs.getDir(path)
  if directory and directory ~= "" and not ensureDirectory(directory) then return false end
  local ok, file = pcall(fs.open, path, "w")
  if not ok or not file then return false end
  local writeOk = pcall(file.write, content)
  pcall(file.close)
  return writeOk
end

local function validPath(path)
  if type(path) ~= "string" then return false end
  if not path:match("^[A-Za-z0-9_./-]+%.lua$") then return false end
  if path:sub(1, 1) == "/" then return false end
  if path:find("..", 1, true) or path:find("//", 1, true) then return false end
  return true
end

local function resolveUrl(feed, path)
  local base = tostring(feed):match("^(.*/)")
  if base then return base .. path end
  return tostring(feed) .. path
end

local function parseManifest(text)
  if type(textutils) ~= "table" or type(textutils.unserialiseJSON) ~= "function" then
    return nil, "JSON API unavailable"
  end
  local ok, manifest, err = pcall(textutils.unserialiseJSON, text)
  if not ok then return nil, tostring(manifest) end
  if not manifest then return nil, err or "Invalid JSON manifest" end
  if type(manifest) ~= "table" then return nil, "Manifest must be a JSON object" end
  if type(manifest.version) ~= "string" or not manifest.version:match("^%d+%.%d+%.%d+") then
    return nil, "Manifest needs a semantic version"
  end
  if type(manifest.files) ~= "table" or #manifest.files == 0 then
    return nil, "Manifest has no files"
  end
  local seen = {}
  for index, path in ipairs(manifest.files) do
    if not validPath(path) then return nil, "Unsafe file path at index " .. tostring(index) end
    if seen[path] then return nil, "Duplicate file path: " .. path end
    seen[path] = true
  end
  return manifest
end

local function fetch(url, maxBytes)
  if type(http) ~= "table" or type(http.get) ~= "function" then return nil, "HTTP API is disabled" end
  local response, err = http.get(url)
  if not response then return nil, tostring(err or "HTTP request failed") end
  local codeOk, code = pcall(response.getResponseCode)
  if codeOk and type(code) == "number" and code >= 400 then
    pcall(response.close)
    return nil, "HTTP " .. tostring(code)
  end
  local ok, body = pcall(response.readAll)
  pcall(response.close)
  if not ok or type(body) ~= "string" then return nil, "Could not read HTTP response" end
  if #body > maxBytes then return nil, "Response exceeds size limit" end
  return body
end

local function retireLegacyStartup()
  if not fs.exists("/startup.lua") then return true end
  if not ensureDirectory("/blueos/data") then return false end
  local backup = "/blueos/data/startup-backup-" .. tostring(os.time()) .. ".lua"
  local ok = pcall(fs.move, "/startup.lua", backup)
  return ok and not fs.exists("/startup.lua")
end

local function install(items)
  local originals = {}
  for _, item in ipairs(items) do
    local target = "/" .. item.path
    if fs.exists(target) then
      local original = readFile(target)
      if original == nil then return nil, "Could not read " .. target end
      originals[item.path] = original
    else
      originals[item.path] = false
    end
  end
  for index, item in ipairs(items) do
    local target = "/" .. item.path
    if not writeFile(target, item.content) then
      for rollback = index, 1, -1 do
        local path = items[rollback].path
        local original = originals[path]
        if original == false then
          pcall(fs.delete, "/" .. path)
        else
          writeFile("/" .. path, original)
        end
      end
      return nil, "Could not write " .. target .. "; rollback attempted"
    end
  end
  if not retireLegacyStartup() then return nil, "Files installed, but the old /startup.lua could not be moved" end
  return true, #items
end

print("BlueOS installer " .. INSTALLER_VERSION)
print("Feed: " .. FEED)
local answer = read("Install or update BlueOS? [y/N] ")
if answer ~= "y" and answer ~= "Y" then
  print("Cancelled")
  return
end

local manifestText, manifestErr = fetch(FEED, MAX_MANIFEST_BYTES)
if not manifestText then
  printError(manifestErr)
  return
end
local manifest, parseErr = parseManifest(manifestText)
if not manifest then
  printError(parseErr)
  return
end
local required = {
  ["startup/blueos.lua"] = true,
  ["blueos/kernel.lua"] = true,
  ["blueos/logo.lua"] = true,
  ["blueos/apps/shutdown.lua"] = true,
  ["blueos/apps/editor.lua"] = true,
  ["blueos/apps/lua.lua"] = true,
  ["blueos/apps/server.lua"] = true,
  ["blueos/apps/turtle.lua"] = true,
  ["blueos/sound.lua"] = true
}
for _, path in ipairs(manifest.files) do required[path] = nil end
if next(required) then
  printError("Manifest is missing required BlueOS core files")
  return
end
print("Manifest " .. manifest.version .. " (" .. tostring(#manifest.files) .. " files)")

local items = {}
local totalBytes = 0
for _, path in ipairs(manifest.files) do
  print("Downloading " .. path)
  local body, fetchErr = fetch(resolveUrl(FEED, path), MAX_FILE_BYTES)
  if not body then
    printError(fetchErr)
    return
  end
  totalBytes = totalBytes + #body
  if totalBytes > MAX_TOTAL_BYTES then
    printError("Update exceeds size limit")
    return
  end
  table.insert(items, {path = path, content = body})
end

local ok, result = install(items)
if not ok then
  printError(result)
  return
end
print("BlueOS " .. manifest.version .. " installed")
print("Reboot to start BlueOS from /startup/blueos.lua")

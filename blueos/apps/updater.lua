local app = {
  name = "updater",
  title = "Internet Updater",
  description = "Update BlueOS over HTTP",
  width = 54,
  height = 17,
  singleton = true
}

function app.create(api)
  return setmetatable({
    updater = api.updater,
    feed = api.config.updateUrl or api.updater.DEFAULT_FEED,
    input = "",
    editing = false,
    state = "idle",
    status = "F5 checks for updates",
    remote = nil,
    requestUrl = nil,
    requestKind = nil,
    pendingPath = nil,
    downloads = nil,
    downloadIndex = 1,
    totalBytes = 0
  }, {__index = app})
end

function app:clearRequest()
  self.requestUrl = nil
  self.requestKind = nil
  self.pendingPath = nil
end

function app:fail(context, message)
  self.state = "error"
  self.status = tostring(message)
  self:clearRequest()
  context.api.notify(self.status)
end

function app:startRequest(context, url, kind, path)
  if type(http) ~= "table" or type(http.request) ~= "function" then
    self:fail(context, "HTTP API is disabled")
    return false
  end
  self.requestUrl = url
  self.requestKind = kind
  self.pendingPath = path
  local ok, result, err = pcall(http.request, {url = url, timeout = 15})
  if not ok then
    self:fail(context, tostring(result))
    return false
  end
  if result == false or (result == nil and err ~= nil) then
    self:fail(context, tostring(err or "Could not start HTTP request"))
    return false
  end
  return true
end

function app:check(context)
  self.remote = nil
  self.state = "checking"
  self.status = "Checking for updates..."
  self:clearRequest()
  self:startRequest(context, self.feed, "manifest")
end

function app:finishInstall(context)
  local ok, result = self.updater.install(self.downloads)
  self:clearRequest()
  if ok then
    self.state = "installed"
    self.status = "Installed " .. self.remote.version .. ". Reboot to apply."
    context.api.notify(self.status)
  else
    self:fail(context, result)
  end
  self.downloads = nil
end

function app:requestNextFile(context)
  if self.downloadIndex > #self.remote.files then
    self:finishInstall(context)
    return
  end
  local path = self.remote.files[self.downloadIndex]
  local url = self.updater.resolveUrl(self.feed, path)
  self.state = "downloading"
  self.status = "Downloading " .. path
  self:startRequest(context, url, "file", path)
end

function app:confirmInstall(context)
  self.state = "downloading"
  self.downloads = {}
  self.downloadIndex = 1
  self.totalBytes = 0
  self.status = "Downloading update..."
  self:requestNextFile(context)
end

function app:httpEvent(context, event, url, payload, response)
  if event == "http_failure" then
    if url == self.requestUrl then
      if response then pcall(response.close) end
      self:fail(context, payload or "HTTP request failed")
      return true
    end
    return false
  end
  if event ~= "http_success" or url ~= self.requestUrl then return false end
  if self.requestKind == "manifest" then
    local body, err = self.updater.readResponse(payload, self.updater.MAX_MANIFEST_BYTES)
    self:clearRequest()
    if not body then
      self:fail(context, err)
      return true
    end
    local manifest, parseErr = self.updater.parseManifest(body)
    if not manifest then
      self:fail(context, parseErr)
      return true
    end
    self.remote = manifest
    local comparison = self.updater.compareVersions(manifest.version, context.api.version)
    if comparison > 0 then
      self.state = "available"
      self.status = "Update " .. manifest.version .. " available. F6 to install."
    elseif comparison == 0 then
      self.state = "current"
      self.status = "BlueOS is up to date (" .. context.api.version .. ")."
    else
      self.state = "older"
      self.status = "Feed version " .. manifest.version .. " is older than " .. context.api.version
    end
    return true
  elseif self.requestKind == "file" then
    local path = self.pendingPath
    local body, err = self.updater.readResponse(payload, self.updater.MAX_FILE_BYTES)
    if not body then
      self:fail(context, err)
      return true
    end
    self.totalBytes = self.totalBytes + #body
    if self.totalBytes > self.updater.MAX_TOTAL_BYTES then
      self:fail(context, "Update exceeds size limit")
      return true
    end
    table.insert(self.downloads, {path = path, content = body})
    self.downloadIndex = self.downloadIndex + 1
    self:clearRequest()
    self:requestNextFile(context)
    return true
  end
  return false
end

function app:render(context)
  local C = context.api.ui.C
  context.screen:put(context.x, context.y, "Internet Updater  v" .. context.api.version, C.cyan, C.black)
  context.screen:put(context.x, context.y + 1, "Feed URL (Tab to edit):", C.lightGray, C.black)
  local feedText = self.editing and self.input or self.feed
  local maxWidth = math.max(1, context.w - 2)
  local shown = feedText
  if #shown > maxWidth then shown = shown:sub(-maxWidth) end
  context.screen:put(context.x, context.y + 2, "> " .. shown, C.yellow, C.black)
  if self.editing then
    local cursorX = math.min(context.x + 2 + #shown, context.x + context.w - 1)
    context.screen:put(cursorX, context.y + 2, "_", C.white, C.black)
  end
  if not feedText:match("^https://") then
    context.screen:put(context.x, context.y + 3, "Warning: plain HTTP is not encrypted", C.yellow, C.black)
  end
  local statusLines = context.api.ui.wrap(self.status, context.w)
  for index = 1, math.min(3, #statusLines) do
    context.screen:put(context.x, context.y + 4 + index - 1, statusLines[index], C.white, C.black)
  end
  if self.state == "confirm" and self.remote then
    context.screen:put(context.x, context.y + context.h - 3, "Install " .. self.remote.version .. "?", C.yellow, C.black)
    context.screen:put(context.x, context.y + context.h - 2, "Enter install  Esc cancel", C.lightGray, C.black)
  else
    context.screen:put(context.x, context.y + context.h - 2, "Tab edit  F5 check  F6 install", C.lightGray, C.black)
    context.screen:put(context.x, context.y + context.h - 1, "Esc close", C.lightGray, C.black)
  end
end

function app:key(context, keyCode)
  local keys = context.api.ui.keys
  if self.state == "confirm" then
    if keyCode == keys.enter then
      self:confirmInstall(context)
    elseif keyCode == keys.esc then
      self.state = "available"
      self.status = "Install cancelled"
    end
    return true
  end
  if self.editing then
    if keyCode == keys.esc then
      self.editing = false
      self.input = self.feed
      self.status = "Edit cancelled"
    elseif keyCode == keys.enter then
      if not self.input:match("^https?://") then
        context.api.notify("Feed must use http:// or https://")
        return true
      end
      self.feed = self.input
      context.api.setConfig("updateUrl", self.feed)
      self.editing = false
      self.remote = nil
      self.state = "idle"
      self.status = "Feed saved. F5 to check."
    elseif keyCode == keys.backspace then
      self.input = self.input:sub(1, #self.input - 1)
    end
    return true
  end
  local busy = self.state == "checking" or self.state == "downloading"
  if busy and keyCode == keys.esc then
    self.state = "idle"
    self.status = "Update cancelled"
    self.downloads = nil
    self:clearRequest()
    return true
  elseif busy and (keyCode == keys.tab or keyCode == keys.f5 or keyCode == 63) then
    context.api.notify("Update request in progress")
    return true
  end
  if keyCode == keys.tab then
    self.editing = true
    self.input = self.feed
    return true
  elseif keyCode == keys.f5 or keyCode == 63 then
    self:check(context)
    return true
  elseif keyCode == keys.f6 or keyCode == 64 then
    if self.remote and self.state == "available" then
      self.state = "confirm"
    else
      context.api.notify("Check for an available update first")
    end
    return true
  end
  return false
end

function app:char(context, char)
  if self.state == "confirm" then return true end
  if self.editing then
    if char >= " " and char ~= "\127" and #self.input < 200 then self.input = self.input .. char end
    return true
  end
  return false
end

return app

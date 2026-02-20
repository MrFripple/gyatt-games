-- Remodel script: extracts all scripts from .rbxl into src/ folder
local game = remodel.readPlaceFile("game/dvn_main_game_OSS.rbxl")

local function sanitize(name)
  return name:gsub("[^%w_%-]", "_")
end

local function writeScript(instance, path)
  local source = remodel.getRawProperty(instance, "Source")
  if source and #source > 0 then
    remodel.createDirAll(path)
    local ext = ".lua"
    if instance.ClassName == "Script" then
      ext = ".server.lua"
    elseif instance.ClassName == "LocalScript" then
      ext = ".client.lua"
    end
    remodel.writeFile(path .. "/" .. sanitize(instance.Name) .. ext, source)
  end
end

local function recurse(instance, path)
  local className = instance.ClassName
  if className == "Script" or className == "LocalScript" or className == "ModuleScript" then
    writeScript(instance, path)
  end
  for _, child in ipairs(instance:GetChildren()) do
    local childPath = path .. "/" .. sanitize(child.Name)
    recurse(child, childPath)
  end
end

local services = {
  "ServerScriptService",
  "ReplicatedStorage",
  "StarterPlayer",
  "StarterGui",
  "Workspace",
}

for _, serviceName in ipairs(services) do
  local ok, service = pcall(function()
    return game[serviceName]
  end)
  if ok and service then
    recurse(service, "src/" .. serviceName)
  end
end

print("Done! Scripts extracted to src/")

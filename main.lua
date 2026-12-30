local Licence = ... or {}
local Directory = "koreanv5"
local Queue = queue_on_teleport or queueonteleport or (syn and syn.queue_on_teleport)

if game.GameId ~= 2619619496 then
    warn("[KoreanV5] This project currently supports BedWars only.")
    return
end

if shared.vape then
    pcall(function()
        shared.vape:Uninject()
    end)
    shared.vape = nil
end

if Queue and not shared.KoreanV5TeleportQueued then
    shared.KoreanV5TeleportQueued = true

    local key = tostring(Licence.Key or "")
    local premium = Licence.Premium == true
    local keyLiteral = string.format("%q", key)
    local premiumLiteral = premium and "true" or "false"
    local initUrl = "https://raw.githubusercontent.com/enhancementx/KoreanV5/main/init.lua"

    local queuedScript = string.format([[
if shared.KoreanV5QueueRan then return end
shared.KoreanV5QueueRan = true
local ok, source = pcall(function()
    return game:HttpGet(%q, true)
end)
if not ok or type(source) ~= "string" or source == "" or source == "404: Not Found" then
    warn("[KoreanV5] Could not fetch the GitHub loader after teleport: " .. tostring(source))
    return
end
local chunk, compileError = loadstring(source, "KoreanV5/init")
if not chunk then
    warn("[KoreanV5] Could not compile loader: " .. tostring(compileError))
    return
end
chunk({Key = %s, Premium = %s})
]], initUrl, keyLiteral, premiumLiteral)

    pcall(Queue, queuedScript)
    pcall(function()
        local players = game:GetService("Players")
        local teleportService = game:GetService("TeleportService")
        local localPlayer = players.LocalPlayer
        teleportService.TeleportInitFailed:Connect(function(player)
            if player == localPlayer then
                pcall(Queue, queuedScript)
            end
        end)
    end)
end

local gamePath = Directory .. "/games/bedwars.luau"
local gameSource = readfile(gamePath)
local gameChunk, gameError = loadstring(gameSource, "KoreanV5/bedwars")
if not gameChunk then
    warn("[KoreanV5] Could not compile BedWars module: " .. tostring(gameError))
    return
end

gameChunk()

local premiumPath = Directory .. "/games/bedwars-premium.luau"
local found, premiumChunk = pcall(function()
    if not isfile(premiumPath) then
        return nil
    end
    local premiumSource = readfile(premiumPath)
    return loadstring(premiumSource, "KoreanV5/premium")
end)
if found and premiumChunk then
    task.spawn(premiumChunk, {key = Licence.Key, premium = Licence.Premium == true})
end

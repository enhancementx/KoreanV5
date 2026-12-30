local OWNER = "enhancementx"
local REPOSITORY = "KoreanV5"
local BRANCH = "main"
local DIRECTORY = "koreanv5"
local RAW_ROOT = "https://raw.githubusercontent.com/" .. OWNER .. "/" .. REPOSITORY .. "/" .. BRANCH
local MANIFEST_URL = RAW_ROOT .. "/manifest.json"

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local HttpService = game:GetService("HttpService")
local Licence = ... or {}
Licence.Key = Licence.Key or script_key or "KEY-HERE"
Licence.Premium = Licence.Premium == true

local function IsFile(path)
    if type(isfile) == "function" then
        local ok, result = pcall(isfile, path)
        if ok then
            return result == true
        end
    end
    if type(readfile) == "function" then
        local ok = pcall(readfile, path)
        return ok
    end
    return false
end

local function IsFolder(path)
    if type(isfolder) ~= "function" then
        return false
    end
    local ok, result = pcall(isfolder, path)
    return ok and result == true
end

local function EnsureFolder(path)
    if IsFolder(path) then
        return true
    end
    if type(makefolder) ~= "function" then
        return false
    end

    local current = ""
    for segment in string.gmatch(path, "[^/]+") do
        current = current == "" and segment or (current .. "/" .. segment)
        if not IsFolder(current) then
            local ok = pcall(makefolder, current)
            if not ok and not IsFolder(current) then
                return false
            end
        end
    end
    return IsFolder(path)
end

local function EnsureParent(path)
    local parent = string.match(path, "^(.*)/[^/]+$")
    return parent == nil or parent == "" or EnsureFolder(parent)
end

local function HttpGet(url)
    if type(game.HttpGet) ~= "function" then
        return nil, "game:HttpGet is unavailable"
    end
    local ok, body = pcall(function()
        return game:HttpGet(url, true)
    end)
    if not ok or type(body) ~= "string" then
        return nil, tostring(body)
    end
    if body == "404: Not Found" or string.find(body, "<title>404", 1, true) then
        return nil, "GitHub returned 404"
    end
    return body
end

local function SafeRelativePath(path)
    if type(path) ~= "string" or path == "" then
        return false
    end
    if string.sub(path, 1, 1) == "/" or string.find(path, "\\", 1, true) then
        return false
    end
    for segment in string.gmatch(path, "[^/]+") do
        if segment == ".." or segment == "." or segment == "" then
            return false
        end
        if not string.match(segment, "^[%w%._%-]+$") then
            return false
        end
    end
    return true
end

local function DownloadManifest()
    local separator = string.find(MANIFEST_URL, "?", 1, true) and "&" or "?"
    local body, err = HttpGet(MANIFEST_URL .. separator .. "t=" .. tostring(os.time()))
    if not body then
        return nil, "Unable to get manifest: " .. tostring(err)
    end

    local ok, manifest = pcall(function()
        return HttpService:JSONDecode(body)
    end)
    if not ok or type(manifest) ~= "table" or type(manifest.files) ~= "table" then
        return nil, "The GitHub manifest is invalid. Run upload.bat again."
    end
    if type(manifest.version) ~= "string" or manifest.version == "" then
        return nil, "The GitHub manifest has no version. Run upload.bat again."
    end
    return manifest
end

local function DownloadProject(manifest)
    if not EnsureFolder(DIRECTORY) then
        return false, "Could not create the local KoreanV5 folder"
    end

    local versionFile = DIRECTORY .. "/commit.txt"
    local installedVersion = IsFile(versionFile) and readfile(versionFile) or ""
    local needsUpdate = installedVersion ~= manifest.version
    local failures = {}
    local downloaded = 0

    for _, relativePath in ipairs(manifest.files) do
        if not SafeRelativePath(relativePath) then
            table.insert(failures, "Rejected unsafe path in manifest: " .. tostring(relativePath))
            continue
        end

        -- init.lua is already executing from the GitHub loadstring URL.
        -- Do not request it a second time or require a cached local copy.
        if relativePath == "init.lua" then
            continue
        end

        local targetPath = DIRECTORY .. "/" .. relativePath
        local isUserData = string.sub(relativePath, 1, 9) == "dropdown/"
        local shouldPreserve = isUserData and IsFile(targetPath)
        local shouldDownload = not shouldPreserve and (needsUpdate or not IsFile(targetPath))

        if shouldDownload then
            if not EnsureParent(targetPath) then
                table.insert(failures, "Could not create folder for " .. relativePath)
                continue
            end

            local url = RAW_ROOT .. "/" .. relativePath .. "?v=" .. manifest.version
            local content, err = HttpGet(url)
            if content == nil then
                table.insert(failures, relativePath .. ": " .. tostring(err))
            elseif type(writefile) ~= "function" then
                table.insert(failures, "writefile is unavailable")
            else
                local ok, writeErr = pcall(writefile, targetPath, content)
                if ok then
                    downloaded += 1
                else
                    table.insert(failures, relativePath .. ": " .. tostring(writeErr))
                end
            end
        end
    end

    local required = {
        "main.lua",
        "games/bedwars.luau",
    }
    for _, relativePath in ipairs(required) do
        if not IsFile(DIRECTORY .. "/" .. relativePath) then
            table.insert(failures, "Required file is missing: " .. relativePath)
        end
    end

    if #failures > 0 then
        warn("[KoreanV5] Some files could not be updated; check your GitHub repository and executor HTTP access.")
        for _, failure in ipairs(failures) do
            warn("[KoreanV5] " .. failure)
        end
        return false, "Download incomplete"
    end

    if type(writefile) == "function" then
        pcall(writefile, versionFile, manifest.version)
    end

    if downloaded > 0 then
        warn(string.format("[KoreanV5] Downloaded/updated %d files (version %s)", downloaded, manifest.version))
    else
        warn(string.format("[KoreanV5] Files are up to date (version %s)", manifest.version))
    end
    return true
end

local function Start()
    local manifest, manifestError = DownloadManifest()
    if not manifest then
        warn("[KoreanV5] " .. tostring(manifestError))
        return nil
    end

    local downloaded, downloadError = DownloadProject(manifest)
    if not downloaded then
        warn("[KoreanV5] " .. tostring(downloadError))
        return nil
    end

    local mainPath = DIRECTORY .. "/main.lua"
    local mainSource = readfile(mainPath)
    local mainChunk, loadError = loadstring(mainSource, "KoreanV5/main")
    if not mainChunk then
        warn("[KoreanV5] Could not compile main.lua: " .. tostring(loadError))
        return nil
    end
    return mainChunk(Licence)
end

local environment = (type(getgenv) == "function" and getgenv()) or _G
if type(environment) == "table" then
    environment.KoreanV5Switch = function()
        local active = shared.KoreanV5 or shared.Cat
        if active and type(active.Destroy) == "function" then
            pcall(function()
                active:Destroy()
            end)
        end
        if shared.vape and type(shared.vape.Uninject) == "function" then
            pcall(function()
                shared.vape:Uninject()
            end)
        end
        shared.KoreanV5 = nil
        shared.Cat = nil
        shared.vape = nil
        return Start()
    end
end

return Start()

-- Server validates and stores loadout choices. Selecting does not spawn or reset the character.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ArenaBowl = require(script.Parent.ArenaBowl)
local VehicleDefinitions = require(script.Parent.VehicleDefinitions)
local VehicleFactory = require(script.Parent.VehicleFactory)
local CombatController = require(script.Parent.CombatController)
local lastSelectionAt = {}
local showcaseConnections = {}
local LoadoutController = {}

local function previewSpawnCFrame(player, config)
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if not root then return nil end

    -- Park the selected vehicle beside the lobby avatar, in the same bowl scene.
    local position = root.Position + root.CFrame.RightVector * 6.5
    local radius = Vector3.new(position.X, 0, position.Z).Magnitude
    position = Vector3.new(position.X, ArenaBowl.SurfaceHeight(radius) + config.SeatOffsetY, position.Z)
    local surfaceNormal = ArenaBowl.SurfaceNormalAt(position.X, position.Z)
    local forward = root.CFrame.LookVector
    forward = forward - surfaceNormal * forward:Dot(surfaceNormal)
    if forward.Magnitude < 0.01 then forward = Vector3.new(0, 0, -1) end
    return CFrame.lookAt(position, position + forward.Unit, surfaceNormal)
end

local function refreshShowcase(player, vehicleName)
    if player:GetAttribute("InLobby") ~= true then return end
    local previous = workspace:FindFirstChild("MadWheelShowcase_" .. player.UserId)
    if previous then previous:Destroy() end
    local config = VehicleDefinitions.get(vehicleName)
    local spawnCFrame = previewSpawnCFrame(player, config)
    if not spawnCFrame then return end

    local ok, model = pcall(function()
        return VehicleFactory.create(player, spawnCFrame, config, true)
    end)
    if not ok then
        warn("[MadWheel] Could not build lobby vehicle preview: " .. tostring(model))
    elseif model and player:GetAttribute("InLobby") ~= true then
        -- A preview build may yield while loading content; never leave a late
        -- preview behind after the player has pressed Play.
        model:Destroy()
    end
end

function LoadoutController.Showcase(player)
    if not showcaseConnections[player] then
        showcaseConnections[player] = player.CharacterAdded:Connect(function()
            task.defer(function()
                if player.Parent == Players and player:GetAttribute("InLobby") == true then
                    refreshShowcase(player, player:GetAttribute("SelectedVehicle") or VehicleDefinitions.DefaultVehicle)
                end
            end)
        end)
    end
    refreshShowcase(player, player:GetAttribute("SelectedVehicle") or VehicleDefinitions.DefaultVehicle)
end

function LoadoutController.ClearShowcase(player)
    local showcase = workspace:FindFirstChild("MadWheelShowcase_" .. player.UserId)
    if showcase then showcase:Destroy() end
end

function LoadoutController.Init()
    local event = ReplicatedStorage:FindFirstChild("SelectLoadout")
    if not event then
        event = Instance.new("RemoteEvent")
        event.Name = "SelectLoadout"
        event.Parent = ReplicatedStorage
    end
    Players.PlayerRemoving:Connect(function(player)
        local connection = showcaseConnections[player]
        if connection then connection:Disconnect() end
        showcaseConnections[player] = nil
        lastSelectionAt[player] = nil
    end)

    event.OnServerEvent:Connect(function(player, vehicleName, weaponName)
        local now = os.clock()
        if now - (lastSelectionAt[player] or 0) < 0.5 then return end
        if player:GetAttribute("InLobby") ~= true then return end
        if not VehicleDefinitions.isValid(vehicleName) or not CombatController.IsValidWeapon(weaponName) then return end
        lastSelectionAt[player] = now
        player:SetAttribute("SelectedVehicle", vehicleName)
        local vehicleConfig = VehicleDefinitions.get(vehicleName)
        player:SetAttribute("ActiveSkill", vehicleConfig.Skill and vehicleConfig.Skill.Name or nil)
        player:SetAttribute("SelectedWeapon", weaponName)
        player:SetAttribute("HasSelectedLoadout", true)
        refreshShowcase(player, vehicleName)
    end)
end

return LoadoutController

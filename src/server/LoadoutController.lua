-- Server validates and stores loadout choices. Selecting does not spawn or reset the character.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VehicleDefinitions = require(script.Parent.VehicleDefinitions)
local VehicleFactory = require(script.Parent.VehicleFactory)
local CombatController = require(script.Parent.CombatController)
local lastSelectionAt = {}
local LoadoutController = {}

local function refreshShowcase(player, vehicleName)
    local previous = workspace:FindFirstChild("MadWheelShowcase_" .. player.UserId)
    if previous then previous:Destroy() end
    local config = VehicleDefinitions.get(vehicleName)
    local ok, model = pcall(function()
        return VehicleFactory.create(player, CFrame.new(0, -1000, 0), config, true)
    end)
    if not ok then
        warn("[MadWheel] Could not build lobby vehicle preview: " .. tostring(model))
    end
end

function LoadoutController.Showcase(player)
    refreshShowcase(player, player:GetAttribute("SelectedVehicle") or VehicleDefinitions.DefaultVehicle)
end

function LoadoutController.Init()
    local event = ReplicatedStorage:FindFirstChild("SelectLoadout")
    if not event then
        event = Instance.new("RemoteEvent")
        event.Name = "SelectLoadout"
        event.Parent = ReplicatedStorage
    end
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

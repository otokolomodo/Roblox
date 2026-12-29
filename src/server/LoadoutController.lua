-- Validates the player's one-vehicle / one-weapon loadout before spawning.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VehicleDefinitions = require(script.Parent.VehicleDefinitions)
local CombatController = require(script.Parent.CombatController)

local LoadoutController = {}

function LoadoutController.Init()
    local event = ReplicatedStorage:FindFirstChild("SelectLoadout")
    if not event then
        event = Instance.new("RemoteEvent")
        event.Name = "SelectLoadout"
        event.Parent = ReplicatedStorage
    end

    event.OnServerEvent:Connect(function(player, vehicleName, weaponName)
        if not VehicleDefinitions.isValid(vehicleName) or not CombatController.IsValidWeapon(weaponName) then
            return
        end

        player:SetAttribute("SelectedVehicle", vehicleName)
        player:SetAttribute("SelectedWeapon", weaponName)
        player:LoadCharacter()
    end)
end

return LoadoutController

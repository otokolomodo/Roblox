-- Server validates and stores loadout choices. Selecting does not spawn or reset the character.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VehicleDefinitions = require(script.Parent.VehicleDefinitions)
local CombatController = require(script.Parent.CombatController)
local lastSelectionAt = {}
local LoadoutController = {}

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
        player:SetAttribute("SelectedWeapon", weaponName)
        player:SetAttribute("HasSelectedLoadout", true)
    end)
end

return LoadoutController

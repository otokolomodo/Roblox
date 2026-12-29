-- Validates the player's one-vehicle / one-weapon loadout before spawning.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VehicleDefinitions = require(script.Parent.VehicleDefinitions)
local CombatController = require(script.Parent.CombatController)
local Workspace = game:GetService("Workspace")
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
        if now - (lastSelectionAt[player] or 0) < 3 then return end
        local state = Workspace:GetAttribute("MatchState")
        local alreadySelected = player:GetAttribute("HasSelectedLoadout") == true
        if state == "Active" and alreadySelected then return end
        if not VehicleDefinitions.isValid(vehicleName) or not CombatController.IsValidWeapon(weaponName) then
            return
        end
        lastSelectionAt[player] = now

        player:SetAttribute("SelectedVehicle", vehicleName)
        player:SetAttribute("SelectedWeapon", weaponName)
        player:SetAttribute("HasSelectedLoadout", true)
        player:LoadCharacter()
    end)
end

return LoadoutController

-- Builds Raycer-compatible vehicle models and attaches MadWheel visual shells.
local VehicleFactory = {}

local AssetService = game:GetService("AssetService")
local InsertService = game:GetService("InsertService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local raycerModule = ReplicatedStorage:WaitForChild("MadWheelShared"):WaitForChild("Raycer")
local Raycer = require(raycerModule)

local CREATOR_STORE_ASSETS = {
    Wheelchair = 136484762793914,
    ["Trash Can"] = 5018305314,
    Lawnmower = 404730882,
    ["Gaming Chair"] = 9435226454,
    ["Sitting Closet"] = 961375507,
    ["Shopping Cart"] = 14425133205,
}


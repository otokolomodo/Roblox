-- MadWheel FFA server: circular arena, six vehicles, separate damage pools, ragdoll and combat.
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local VehicleDefinitions = require(script.Parent.VehicleDefinitions)
local VehiclePhysics = require(script.Parent.VehiclePhysics)
local VehicleFactory = require(script.Parent.VehicleFactory)
local DamageController = require(script.Parent.DamageController)
local RagdollController = require(script.Parent.RagdollController)
local CombatController = require(script.Parent.CombatController)
local LoadoutController = require(script.Parent.LoadoutController)
local SkillController = require(script.Parent.SkillController)
local MatchController = require(script.Parent.MatchController)

local ARENA_RADIUS = 100
local SPAWN_RADIUS = 48
local SPAWN_COUNT = 8

Players.CharacterAutoLoads = false

local oldArena = Workspace:FindFirstChild("GeneratedArena")
if oldArena then oldArena:Destroy() end

local arena = Instance.new("Folder")
arena.Name = "GeneratedArena"
arena.Parent = Workspace

Lighting.ClockTime = 17
Lighting.Brightness = 2
Lighting.EnvironmentDiffuseScale = 0.35
Lighting.EnvironmentSpecularScale = 0.5
Lighting.Ambient = Color3.fromRGB(95, 105, 135)
Lighting.OutdoorAmbient = Color3.fromRGB(120, 130, 155)

-- The arena remains a single flat circular platform with no interior obstacles.
local arenaFloor = Instance.new("Part")
arenaFloor.Name = "ArenaFloor"
arenaFloor.Shape = Enum.PartType.Cylinder
arenaFloor.Size = Vector3.new(4, ARENA_RADIUS * 2, ARENA_RADIUS * 2)
arenaFloor.CFrame = CFrame.new(0, -2, 0) * CFrame.Angles(0, 0, math.rad(90))
arenaFloor.Anchored = true
arenaFloor.TopSurface = Enum.SurfaceType.Smooth
arenaFloor.BottomSurface = Enum.SurfaceType.Smooth
arenaFloor.Color = Color3.fromRGB(48, 52, 61)
arenaFloor.Material = Enum.Material.Concrete
arenaFloor.Parent = arena

local spawnPositions = {}
for index = 1, SPAWN_COUNT do
    local angle = (index - 1) * (2 * math.pi / SPAWN_COUNT)
    local position = Vector3.new(math.cos(angle) * SPAWN_RADIUS, 1.1, math.sin(angle) * SPAWN_RADIUS)
    table.insert(spawnPositions, CFrame.lookAt(position, Vector3.new(0, position.Y, 0)))

    local marker = Instance.new("SpawnLocation")
    marker.Name = "SpawnMarker" .. index
    marker.Size = Vector3.new(6, 1, 6)
    marker.CFrame = CFrame.new(position.X, 0.35, position.Z)
    marker.Anchored = true
    marker.Transparency = 1
    marker.CanCollide = false
    marker.Neutral = true
    marker.Duration = 0
    marker.Parent = arena
end

local vehicles = {}
LoadoutController.Init()
SkillController.Init(vehicles)
CombatController.BindLassoEvent(vehicles)

local function destroyPlayerVehicle(player)
    local record = vehicles[player]
    if record then
        VehicleFactory.destroy(record.model)
        vehicles[player] = nil
    end
end

local function spawnPlayerVehicle(player, character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    local root = character:WaitForChild("HumanoidRootPart", 10)
    if not humanoid or not root or humanoid.Health <= 0 then return end

    destroyPlayerVehicle(player)

    local vehicleName = player:GetAttribute("SelectedVehicle")
    if not VehicleDefinitions.isValid(vehicleName) then
        vehicleName = VehicleDefinitions.DefaultVehicle
        player:SetAttribute("SelectedVehicle", vehicleName)
    end
    local weaponName = player:GetAttribute("SelectedWeapon") or "DualSwords"
    if not CombatController.IsValidWeapon(weaponName) then weaponName = "DualSwords" end

    local config = VehicleDefinitions.get(vehicleName)
    humanoid.MaxHealth = 100
    humanoid.Health = 100
    player:SetAttribute("DriverHP", 100)
    player:SetAttribute("VehicleDestroyed", false)
    local spawnIndex = (player.UserId % #spawnPositions) + 1
    local baseSpawnCFrame = spawnPositions[spawnIndex]
    local spawnCFrame = baseSpawnCFrame * CFrame.new(0, config.ChassisSize.Y / 2 - 0.5, 0)
    root.CFrame = spawnCFrame * CFrame.new(0, config.SeatOffsetY + 3, 0)

    local model, seat = VehicleFactory.create(player, spawnCFrame, config)
    vehicles[player] = {model = model, seat = seat, config = config}
    player:SetAttribute("ActiveSkill", config.Skill and config.Skill.Name or nil)
    player:SetAttribute("SelectedWeapon", weaponName)

    DamageController.BindVehicle(model)
    DamageController.BindCharacter(character, arenaFloor)
    MatchController.OnSpawn(player, humanoid)

    task.wait(0.2)
    if humanoid.Parent and humanoid.Health > 0 and seat.Parent then
        seat:Sit(humanoid)
        task.wait(0.25)
        RagdollController.EnableRagdoll(character)
        CombatController.Equip(player, character, weaponName)
    end

    humanoid.Died:Connect(function()
        task.delay(2, function()
            destroyPlayerVehicle(player)
        end)
    end)
end

local function onPlayerAdded(player)
    if not player:GetAttribute("SelectedVehicle") then
        player:SetAttribute("SelectedVehicle", VehicleDefinitions.DefaultVehicle)
    end
    if not player:GetAttribute("SelectedWeapon") then
        player:SetAttribute("SelectedWeapon", "DualSwords")
    end
    if player:GetAttribute("HasSelectedLoadout") == nil then
        player:SetAttribute("HasSelectedLoadout", false)
    end

    player.CharacterAdded:Connect(function(character)
        task.spawn(spawnPlayerVehicle, player, character)
    end)
    if player.Character then
        task.spawn(spawnPlayerVehicle, player, player.Character)
    end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
    destroyPlayerVehicle(player)
    MatchController.RemovePlayer(player)
end)
for _, player in ipairs(Players:GetPlayers()) do onPlayerAdded(player) end

RunService.Heartbeat:Connect(function()
    for player, record in pairs(vehicles) do
        local model = record.model
        local chassis = model and model.Parent and model.PrimaryPart
        if chassis and record.seat and record.seat.Parent then
            VehiclePhysics.applyDrive(model, record.seat, record.config)
        elseif model and not model.Parent then
            record.model = nil
            player:SetAttribute("ActiveSkill", nil)
        end

        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if humanoid and humanoid.Health > 0 then
            player:SetAttribute("DriverHP", humanoid.Health)
            local function isOutside(position)
                if not position then return false end
                local flat = Vector3.new(position.X, 0, position.Z)
                return flat.Magnitude > ARENA_RADIUS + 2 or position.Y < -25
            end
            if isOutside(chassis and chassis.Position) or isOutside(root and root.Position) then
                humanoid.Health = 0
                MatchController.Eliminate(player, "OutOfBounds")
            end
        end
    end
end)

print("[MadWheel] FFA systems online: six vehicles, ragdoll, damage, skills, loadouts and weapons.")

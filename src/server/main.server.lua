-- MadWheel: lobby-first FFA. Players only enter the arena after an explicit Play request.
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local function getRemote(name)
    local remote = ReplicatedStorage:FindFirstChild(name)
    if not remote then
        remote = Instance.new("RemoteEvent")
        remote.Name = name
        remote.Parent = ReplicatedStorage
    end
    return remote
end
local requestPlay = getRemote("RequestPlay")
local driveRemote = getRemote("DriveVehicle")
local openPage = ReplicatedStorage:FindFirstChild("OpenMadWheelPage")
if not openPage then
    openPage = Instance.new("BindableEvent")
    openPage.Name = "OpenMadWheelPage"
    openPage.Parent = ReplicatedStorage
end
local closePage = ReplicatedStorage:FindFirstChild("CloseMadWheelPage")
if not closePage then
    closePage = Instance.new("BindableEvent")
    closePage.Name = "CloseMadWheelPage"
    closePage.Parent = ReplicatedStorage
end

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
end

local vehicles = {}
local lastPlayRequest = {}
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
    if not humanoid or not root or humanoid.Health <= 0 or player:GetAttribute("PendingMatch") ~= true then return end
    destroyPlayerVehicle(player)

    local vehicleName = player:GetAttribute("SelectedVehicle")
    if not VehicleDefinitions.isValid(vehicleName) then vehicleName = VehicleDefinitions.DefaultVehicle end
    local weaponName = player:GetAttribute("SelectedWeapon") or "DualSwords"
    if not CombatController.IsValidWeapon(weaponName) then weaponName = "DualSwords" end
    local config = VehicleDefinitions.get(vehicleName)
    humanoid.MaxHealth = 100
    humanoid.Health = 100
    humanoid.BreakJointsOnDeath = false
    player:SetAttribute("DriverHP", 100)
    player:SetAttribute("VehicleDestroyed", false)
    player:SetAttribute("InLobby", false)
    player:SetAttribute("PendingMatch", false)
    player:SetAttribute("DriveThrottle", 0)
    player:SetAttribute("DriveSteer", 0)

    local spawnIndex = (player.UserId % #spawnPositions) + 1
    local base = spawnPositions[spawnIndex]
    local spawnCFrame = base * CFrame.new(0, config.ChassisSize.Y / 2 + 2.5, 0)
    local model, chassis = VehicleFactory.create(player, spawnCFrame, config)
    vehicles[player] = {model = model, chassis = chassis, config = config}
    player:SetAttribute("ActiveSkill", config.Skill and config.Skill.Name or nil)

    local mountHeight = math.max(config.SeatOffsetY - config.ChassisSize.Y / 2, 1.4)
    root.CFrame = chassis.CFrame * CFrame.new(0, mountHeight, 0)
    root.Massless = true
    root.CanCollide = false
    local mount = Instance.new("WeldConstraint")
    mount.Name = "MadWheelDriverMount"
    mount.Part0 = chassis
    mount.Part1 = root
    mount.Parent = chassis

    DamageController.BindVehicle(model)
    DamageController.BindCharacter(character, arenaFloor)
    MatchController.OnSpawn(player, humanoid)
    task.wait(0.15)
    if humanoid.Parent and humanoid.Health > 0 and chassis.Parent then
        RagdollController.EnableRagdoll(character)
        CombatController.Equip(player, character, weaponName)
    end
    humanoid.Died:Connect(function()
        task.delay(2, function() destroyPlayerVehicle(player) end)
    end)
end

local function onPlayerAdded(player)
    player:SetAttribute("SelectedVehicle", player:GetAttribute("SelectedVehicle") or VehicleDefinitions.DefaultVehicle)
    player:SetAttribute("SelectedWeapon", player:GetAttribute("SelectedWeapon") or "DualSwords")
    player:SetAttribute("HasSelectedLoadout", false)
    player:SetAttribute("InLobby", true)
    player:SetAttribute("PendingMatch", false)
    player:SetAttribute("DriveThrottle", 0)
    player:SetAttribute("DriveSteer", 0)
    player.CharacterAdded:Connect(function(character)
        if player:GetAttribute("PendingMatch") == true then
            task.spawn(spawnPlayerVehicle, player, character)
        else
            destroyPlayerVehicle(player)
            player:SetAttribute("DriveThrottle", 0)
            player:SetAttribute("DriveSteer", 0)
            player:SetAttribute("InLobby", true)
        end
    end)
    player:LoadCharacter()
end

requestPlay.OnServerEvent:Connect(function(player)
    local now = os.clock()
    if now - (lastPlayRequest[player] or 0) < 2 then return end
    if player:GetAttribute("InLobby") ~= true then return end
    lastPlayRequest[player] = now
    player:SetAttribute("PendingMatch", true)
    player:SetAttribute("InLobby", false)
    player:LoadCharacter()
end)

driveRemote.OnServerEvent:Connect(function(player, throttle, steer)
    if not vehicles[player] or player:GetAttribute("InLobby") == true then return end
    if typeof(throttle) ~= "number" or typeof(steer) ~= "number" then return end
    player:SetAttribute("DriveThrottle", math.clamp(throttle, -1, 1))
    player:SetAttribute("DriveSteer", math.clamp(steer, -1, 1))
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
    destroyPlayerVehicle(player)
    lastPlayRequest[player] = nil
    MatchController.RemovePlayer(player)
end)
for _, player in ipairs(Players:GetPlayers()) do onPlayerAdded(player) end

RunService.Heartbeat:Connect(function()
    for player, record in pairs(vehicles) do
        local model = record.model
        local chassis = model and model.Parent and model.PrimaryPart
        if chassis then
            VehiclePhysics.applyDrive(model, player, record.config)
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
                return Vector3.new(position.X, 0, position.Z).Magnitude > ARENA_RADIUS + 2 or position.Y < -25
            end
            if isOutside(chassis and chassis.Position) or isOutside(root and root.Position) then
                humanoid.Health = 0
                MatchController.Eliminate(player, "OutOfBounds")
            end
        end
    end
end)

print("[MadWheel] Lobby-first FFA, custom vehicle input and four-point suspension online.")

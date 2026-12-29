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
local deathActionRemote = getRemote("MadWheelDeathAction")
local deathActionAt = {}
local handleDeathAction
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

-- Separate lobby stage: the arena itself stays a clean, obstacle-free circle.
local lobbyScene = Workspace:FindFirstChild("LobbyScene")
if lobbyScene then lobbyScene:Destroy() end
lobbyScene = Instance.new("Folder")
lobbyScene.Name = "LobbyScene"
lobbyScene.Parent = Workspace

local function lobbyPart(name, size, cf, color, material, shape)
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.CFrame = cf
    part.Anchored = true
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.Color = color
    part.Material = material or Enum.Material.SmoothPlastic
    if shape then part.Shape = shape end
    part.Parent = lobbyScene
    return part
end
lobbyPart("LobbyFloor", Vector3.new(150, 2, 150), CFrame.new(0, -1, 260), Color3.fromRGB(20, 25, 36), Enum.Material.Metal)
lobbyPart("ShowcaseStage", Vector3.new(140, 1.2, 22), CFrame.new(0, 0.6, 260), Color3.fromRGB(43, 52, 69), Enum.Material.Metal)
lobbyPart("Backdrop", Vector3.new(150, 38, 2), CFrame.new(0, 18, 332), Color3.fromRGB(12, 18, 31), Enum.Material.SmoothPlastic)
lobbyPart("AccentStrip", Vector3.new(150, 0.45, 0.5), CFrame.new(0, 8, 330.7), Color3.fromRGB(0, 190, 220), Enum.Material.Neon)
for _, x in ipairs({-52, 52}) do
    lobbyPart("LightColumn", Vector3.new(3, 28, 3), CFrame.new(x, 13, 318), Color3.fromRGB(36, 49, 68), Enum.Material.Metal)
    local lamp = lobbyPart("ColumnLamp", Vector3.new(0.45, 25, 0.45), CFrame.new(x, 13, 316.2), Color3.fromRGB(0, 185, 220), Enum.Material.Neon)
    local point = Instance.new("PointLight")
    point.Color = lamp.Color
    point.Brightness = 2
    point.Range = 32
    point.Parent = lamp
end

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
    local position = Vector3.new(math.cos(angle) * SPAWN_RADIUS, 0, math.sin(angle) * SPAWN_RADIUS)
    table.insert(spawnPositions, CFrame.lookAt(position, Vector3.new(0, position.Y, 0)))
end

local vehicles = {}
local lobbyShowcases = {}
local lastPlayRequest = {}
LoadoutController.Init()
SkillController.Init(vehicles)
CombatController.BindLassoEvent(vehicles)


local function destroyLobbyShowcase(player)
    local showcase = lobbyShowcases[player]
    if showcase then
        VehicleFactory.destroy(showcase)
        lobbyShowcases[player] = nil
    end
end

local function updateLobbyShowcase(player)
    if player:GetAttribute("InLobby") ~= true then return end
    destroyLobbyShowcase(player)
    local vehicleName = player:GetAttribute("SelectedVehicle")
    if not VehicleDefinitions.isValid(vehicleName) then vehicleName = VehicleDefinitions.DefaultVehicle end
    local config = VehicleDefinitions.get(vehicleName)
    local slotX = player:GetAttribute("LobbySlotX") or 0
    local previewCFrame = CFrame.new(slotX + 4, config.ChassisSize.Y / 2 + 2.45, 260)
    local model = VehicleFactory.create(player, previewCFrame, config, true)
    lobbyShowcases[player] = model
end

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
    destroyLobbyShowcase(player)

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
    player:SetAttribute("DriveBrake", 0)

    local spawnIndex = (player.UserId % #spawnPositions) + 1
    local base = spawnPositions[spawnIndex]
    local spawnCFrame = base * CFrame.new(0, config.ChassisSize.Y / 2 + 1.0, 0)
    local model, chassis = VehicleFactory.create(player, spawnCFrame, config)
    vehicles[player] = {model = model, chassis = chassis, config = config}
    player:SetAttribute("ActiveSkill", config.Skill and config.Skill.Name or nil)

    local mountHeight = config.SeatOffsetY
    local mountOffset = config.DisplayName == "Lawnmower" and CFrame.new(0, mountHeight, 3.4) or CFrame.new(0, mountHeight, 0)
    root.CFrame = chassis.CFrame * mountOffset
    root.Massless = true
    root.CanCollide = false
    local mount = Instance.new("WeldConstraint")
    mount.Name = "MadWheelDriverMount"
    mount.Part0 = chassis
    mount.Part1 = root
    mount.Parent = chassis

    -- Keep the driver's ragdoll limbs from wedging against the chassis while
    -- retaining collisions with the arena, tires, and opponents.
    for _, bodyPart in ipairs(character:GetDescendants()) do
        if bodyPart:IsA("BasePart") and bodyPart ~= root then
            local noChassisCollision = Instance.new("NoCollisionConstraint")
            noChassisCollision.Part0 = bodyPart
            noChassisCollision.Part1 = chassis
            noChassisCollision.Parent = chassis
        end
    end

    DamageController.BindVehicle(model)
    DamageController.BindCharacter(character, arenaFloor)
    MatchController.OnSpawn(player, humanoid)
    if humanoid.Parent and humanoid.Health > 0 and chassis.Parent then
        RagdollController.EnableRagdoll(character)
        CombatController.Equip(player, character, weaponName)
    end
    humanoid.Died:Connect(function()
        player:SetAttribute("DriveThrottle", 0)
        player:SetAttribute("DriveSteer", 0)
        player:SetAttribute("DriveBrake", 1)
        task.delay(2, function() destroyPlayerVehicle(player) end)
        task.delay(10, function()
            if handleDeathAction and player.Parent and player:GetAttribute("Eliminated") == true then
                handleDeathAction(player, "Respawn")
            end
        end)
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
    player:SetAttribute("DriveBrake", 0)
    local lobbySlot = (player.UserId % 8) - 3.5
    player:SetAttribute("LobbySlotX", lobbySlot * 16)
    player:GetAttributeChangedSignal("SelectedVehicle"):Connect(function()
        updateLobbyShowcase(player)
    end)
    player.CharacterAdded:Connect(function(character)
        if player:GetAttribute("PendingMatch") == true then
            task.spawn(spawnPlayerVehicle, player, character)
        else
            destroyPlayerVehicle(player)
            player:SetAttribute("DriveThrottle", 0)
            player:SetAttribute("DriveSteer", 0)
            player:SetAttribute("DriveBrake", 0)
            player:SetAttribute("InLobby", true)
            task.spawn(function()
                local lobbyRoot = character:WaitForChild("HumanoidRootPart", 10)
                if lobbyRoot and player:GetAttribute("InLobby") == true then
                    local slotX = player:GetAttribute("LobbySlotX") or 0
                    lobbyRoot.CFrame = CFrame.new(slotX - 4, 4.2, 260) * CFrame.Angles(0, math.rad(180), 0)
                    updateLobbyShowcase(player)
                end
            end)
        end
    end)
    player:LoadCharacter()
    updateLobbyShowcase(player)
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

handleDeathAction = function(player, action)
    if player.Parent ~= Players or player:GetAttribute("Eliminated") ~= true then return end
    if player:GetAttribute("InLobby") == true then return end
    local now = os.clock()
    if now - (deathActionAt[player] or -math.huge) < 1 then return end
    if action ~= "Respawn" and action ~= "Lobby" then return end
    deathActionAt[player] = now

    player:SetAttribute("DriveThrottle", 0)
    player:SetAttribute("DriveSteer", 0)
    player:SetAttribute("DriveBrake", 1)
    player:SetAttribute("DriveCameraLock", false)
    player:SetAttribute("Eliminated", false)
    player:SetAttribute("EliminationReason", nil)

    if action == "Lobby" or Workspace:GetAttribute("MatchState") == "Finished" then
        MatchController.RemovePlayer(player)
        player:SetAttribute("PendingMatch", false)
        player:SetAttribute("InLobby", true)
        destroyPlayerVehicle(player)
    else
        player:SetAttribute("PendingMatch", true)
        player:SetAttribute("InLobby", false)
    end
    player:LoadCharacter()
end

deathActionRemote.OnServerEvent:Connect(function(player, action)
    handleDeathAction(player, action)
end)

driveRemote.OnServerEvent:Connect(function(player, throttle, steer, brake, cameraYaw, cameraLock)
    if not vehicles[player] or player:GetAttribute("InLobby") == true or player:GetAttribute("VehicleDestroyed") == true or (player:GetAttribute("DriverHP") or 100) <= 0 then return end
    if typeof(throttle) ~= "number" or typeof(steer) ~= "number" or typeof(brake) ~= "number" then return end
    if typeof(cameraYaw) ~= "number" or typeof(cameraLock) ~= "boolean" then return end
    player:SetAttribute("DriveThrottle", math.clamp(throttle, -1, 1))
    player:SetAttribute("DriveSteer", math.clamp(steer, -1, 1))
    player:SetAttribute("DriveBrake", math.clamp(brake, 0, 1))
    player:SetAttribute("DriveCameraYaw", math.clamp(cameraYaw, -math.pi, math.pi))
    player:SetAttribute("DriveCameraLock", cameraLock)
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
    destroyPlayerVehicle(player)
    destroyLobbyShowcase(player)
    lastPlayRequest[player] = nil
    deathActionAt[player] = nil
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
                -- Record the boundary cause before Health=0 fires Humanoid.Died.
                MatchController.Eliminate(player, "OutOfBounds")
                humanoid.Health = 0
            end
        end
    end
end)

print("[MadWheel] Lobby-first FFA, custom vehicle input and four-point suspension online.")

-- MadWheel vertical slice: circular arena + physics ragdoll with player-driven locomotion.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ARENA_RADIUS = 100
local ARENA_THICKNESS = 4
local SPAWN_RADIUS = 28
local SPAWN_COUNT = 8
local SPAWN_HEIGHT = 4.0

Players.CharacterAutoLoads = false
local RagdollController = require(script.Parent:WaitForChild("RagdollController"))
local AvatarRagdollFactory = require(script.Parent:WaitForChild("AvatarRagdollFactory"))
local ActiveRagdollController = require(script.Parent:WaitForChild("ActiveRagdollController"))
local ArenaBowl = require(script.Parent:WaitForChild("ArenaBowl"))
local VehicleDefinitions = require(script.Parent:WaitForChild("VehicleDefinitions"))
local VehicleFactory = require(script.Parent:WaitForChild("VehicleFactory"))
local DamageController = require(script.Parent:WaitForChild("DamageController"))
local SkillController = require(script.Parent:WaitForChild("SkillController"))
local CombatController = require(script.Parent:WaitForChild("CombatController"))
local LoadoutController = require(script.Parent:WaitForChild("LoadoutController"))
local BotController = require(script.Parent:WaitForChild("BotController"))

local function ensureInstance(className, name)
    local object = ReplicatedStorage:FindFirstChild(name)
    if object then return object end
    object = Instance.new(className)
    object.Name = name
    object.Parent = ReplicatedStorage
    return object
end

local requestPlay = ensureInstance("RemoteEvent", "RequestPlay")
local deathActionEvent = ensureInstance("RemoteEvent", "MadWheelDeathAction")
ensureInstance("BindableEvent", "OpenMadWheelPage")
ensureInstance("BindableEvent", "CloseMadWheelPage")
LoadoutController.Init()

local inputEvent = ReplicatedStorage:FindFirstChild("MadWheelRagdollInput")
if not inputEvent then
    inputEvent = Instance.new("RemoteEvent")
    inputEvent.Name = "MadWheelRagdollInput"
    inputEvent.Parent = ReplicatedStorage
end

local jumpTimes = {}
local deathActionPending = {}
local activeVehicles = {}
SkillController.Init(activeVehicles)
CombatController.BindLassoEvent(activeVehicles)

inputEvent.OnServerEvent:Connect(function(player, action, value)
    local character = player.Character
    if not character or not character:GetAttribute("MadWheelRagdoll")
        or character:GetAttribute("MadWheelRagdollMode") ~= "active" then
        return
    end

    if action == "move" and typeof(value) == "Vector3" then
        ActiveRagdollController.SetMoveDirection(character, value)
    elseif action == "look" and typeof(value) == "Vector3" then
        ActiveRagdollController.SetLookDirection(character, value)
    elseif action == "debugFloppy" and typeof(value) == "boolean" then
        ActiveRagdollController.SetFullFloppy(character, value)
    elseif action == "jump" then
        local now = os.clock()
        if now - (jumpTimes[player] or 0) < 0.18 then return end
        -- Do not consume the debounce when a jump is rejected as airborne.
        -- Otherwise one early tap creates an artificial dead period.
        if ActiveRagdollController.Jump(character) then
            jumpTimes[player] = now
        end
    end
end)

local previousArena = Workspace:FindFirstChild("GeneratedArena")
if previousArena then previousArena:Destroy() end
local arena = Instance.new("Folder")
arena.Name = "GeneratedArena"
arena.Parent = Workspace

local arenaFloor = Instance.new("Part")
arenaFloor.Name = "ArenaFloor"
arenaFloor.Shape = Enum.PartType.Cylinder
arenaFloor.Size = Vector3.new(ARENA_THICKNESS, ARENA_RADIUS * 2, ARENA_RADIUS * 2)
arenaFloor.CFrame = CFrame.new(0, -ARENA_THICKNESS / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
arenaFloor.Anchored = true
arenaFloor.Transparency = 1
arenaFloor.CanCollide = false
arenaFloor.CanTouch = false
arenaFloor.CanQuery = false
arenaFloor.TopSurface = Enum.SurfaceType.Smooth
arenaFloor.BottomSurface = Enum.SurfaceType.Smooth
arenaFloor.Color = Color3.fromRGB(55, 59, 68)
arenaFloor.Material = Enum.Material.Concrete
arenaFloor.Parent = arena

-- Keep this legacy deck only as a non-colliding query-free safety reference.
-- The bowl centre and ramp wedges are the sole physical ground surface; a flat
-- hidden deck here would flatten the bowl gameplay and create stacked floors.
local arenaCollisionFloor = Instance.new("Part")
arenaCollisionFloor.Name = "ArenaCollisionFloor"
arenaCollisionFloor.Size = Vector3.new(ARENA_RADIUS * 2, ARENA_THICKNESS, ARENA_RADIUS * 2)
arenaCollisionFloor.CFrame = CFrame.new(0, -ARENA_THICKNESS / 2, 0)
arenaCollisionFloor.Anchored = true
arenaCollisionFloor.Transparency = 1
arenaCollisionFloor.CastShadow = false
arenaCollisionFloor.CanCollide = false
arenaCollisionFloor.CollisionGroup = "Default"
arenaCollisionFloor.CanTouch = false
arenaCollisionFloor.CanQuery = false
arenaCollisionFloor.TopSurface = Enum.SurfaceType.Smooth
arenaCollisionFloor.BottomSurface = Enum.SurfaceType.Smooth
arenaCollisionFloor.Parent = arena
ArenaBowl.Create(arena)
BotController.Init(arena)

-- Explicit spawn marker; non-collidable so it cannot snag ragdoll feet.
local spawnPoint = Instance.new("SpawnLocation")
spawnPoint.Name = "MadWheelSpawnPoint"
spawnPoint.Size = Vector3.new(8, 1, 8)
spawnPoint.CFrame = CFrame.new(0, 0.5, 0)
spawnPoint.Anchored = true
spawnPoint.Transparency = 1
spawnPoint.CanCollide = false
spawnPoint.CanTouch = false
spawnPoint.CanQuery = false
spawnPoint.Neutral = true
spawnPoint.Enabled = false
spawnPoint.Duration = 0
spawnPoint.Parent = arena

Lighting.ClockTime = 14.5
Lighting.Brightness = 2.5
Lighting.Ambient = Color3.fromRGB(145, 150, 165)
Lighting.OutdoorAmbient = Color3.fromRGB(165, 170, 185)
Lighting.EnvironmentDiffuseScale = 1
Lighting.EnvironmentSpecularScale = 0.55

local spawnCFrames = {}
for index = 1, SPAWN_COUNT do
    local angle = (index - 1) * (2 * math.pi / SPAWN_COUNT)
    local offset = Vector3.new(math.cos(angle) * SPAWN_RADIUS, SPAWN_HEIGHT, math.sin(angle) * SPAWN_RADIUS)
    local position = Vector3.new(offset.X, ArenaBowl.SurfaceHeight(SPAWN_RADIUS) + SPAWN_HEIGHT, offset.Z)
    table.insert(spawnCFrames, CFrame.lookAt(position, Vector3.new(0, position.Y, 0)))
end

local loadAvatarRagdollCharacter

local function spawnRagdoll(player, character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    local root = character:WaitForChild("HumanoidRootPart", 10)
    if not humanoid or not root or player.Character ~= character then return end
    if character:GetAttribute("MadWheelSpawnStarted") then return end
    character:SetAttribute("MadWheelSpawnStarted", true)
    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false
    humanoid.MaxHealth = 100
    humanoid.Health = 100
    player:SetAttribute("DriverHP", 100)
    character:SetAttribute("MadWheelDeathHandled", false)
    humanoid.Died:Connect(function()
        ActiveRagdollController.Stop(character)
        local record = activeVehicles[player]
        if record then VehicleFactory.destroy(record.model); activeVehicles[player] = nil end
        if character:GetAttribute("MadWheelDeathHandled") then return end
        character:SetAttribute("MadWheelDeathHandled", true)
        player:SetAttribute("DriverHP", 0)
        player:SetAttribute("Eliminated", true)
        player:SetAttribute("EliminatedAt", Workspace:GetServerTimeNow())
        deathActionEvent:FireClient(player, "died")
        -- Server-owned fallback: the client countdown is presentation only.
        task.delay(10, function()
            if player.Parent ~= Players or player.Character ~= character
                or player:GetAttribute("Eliminated") ~= true or deathActionPending[player] then
                return
            end
            deathActionPending[player] = true
            player:SetAttribute("Eliminated", false)
            player:SetAttribute("EliminatedAt", nil)
            player:SetAttribute("InLobby", false)
            if character.Parent then character:Destroy() end
            if player.Character == character then player.Character = nil end
            if player.Parent == Players then
                task.spawn(loadAvatarRagdollCharacter, player)
            end
        end)
    end)
    character:PivotTo(spawnCFrames[(player.UserId % #spawnCFrames) + 1])
    RunService.Heartbeat:Wait()
    if player.Character ~= character or humanoid.Health <= 0 then return end

    local groundParams = RaycastParams.new()
    groundParams.FilterType = Enum.RaycastFilterType.Exclude
    groundParams.FilterDescendantsInstances = {character}
    local groundHit = Workspace:Raycast(root.Position, Vector3.new(0, -32, 0), groundParams)
    if not groundHit or not groundHit.Instance:IsDescendantOf(arena) then
        character:SetAttribute("MadWheelSpawnStarted", false)
        warn("[MadWheel] Spawn aborted: arena floor raycast did not hit the bowl.")
        return
    end

    local selectedVehicle = player:GetAttribute("SelectedVehicle") or VehicleDefinitions.DefaultVehicle
    local vehicleConfig = VehicleDefinitions.get(selectedVehicle)
    local characterSpawnCFrame = spawnCFrames[(player.UserId % #spawnCFrames) + 1]
    local vehicleSpawnCFrame = characterSpawnCFrame
        + Vector3.new(0, vehicleConfig.SeatOffsetY - SPAWN_HEIGHT, 0)
    local vehiclePosition = vehicleSpawnCFrame.Position
    local surfaceNormal = ArenaBowl.SurfaceNormalAt(vehiclePosition.X, vehiclePosition.Z)
    local vehicleForward = vehicleSpawnCFrame.LookVector
    vehicleForward = vehicleForward - surfaceNormal * vehicleForward:Dot(surfaceNormal)
    if vehicleForward.Magnitude < 0.01 then vehicleForward = Vector3.new(0, 0, -1) end
    vehicleSpawnCFrame = CFrame.lookAt(vehiclePosition, vehiclePosition + vehicleForward.Unit, surfaceNormal)

    -- Seat the intact Humanoid first. Roblox refuses VehicleSeat:Sit after the
    -- Humanoid state machine has been disabled for physical ragdoll.
    local vehicleOk, vehicle, driveSeat = pcall(function()
        return VehicleFactory.create(player, vehicleSpawnCFrame, vehicleConfig, false)
    end)
    if not vehicleOk then
        warn("[MadWheel] Vehicle creation failed; using on-foot ragdoll: " .. tostring(vehicle))
        vehicle, driveSeat = nil, nil
    elseif vehicle and driveSeat then
        local driverCharacter = Instance.new("ObjectValue")
        driverCharacter.Name = "DriverCharacter"
        driverCharacter.Value = character
        driverCharacter.Parent = vehicle
        -- The avatar is initially staged several studs above the bowl so its
        -- feet can clear the ramp. VehicleSeat:Sit can silently reject a
        -- Humanoid that is outside its activation radius, even when both
        -- instances are already in Workspace. Stage the root directly above
        -- the seat before asking Roblox to create the seat weld.
        character:PivotTo(driveSeat.CFrame * CFrame.new(0, 2.25, 0))
        RunService.Heartbeat:Wait()
        driveSeat:Sit(humanoid)
        RunService.Heartbeat:Wait()
        if driveSeat.Occupant ~= humanoid then
            -- Retry once after a fresh physics step; do not activate the
            -- mounted ragdoll until the seat confirms its actual occupant.
            character:PivotTo(driveSeat.CFrame * CFrame.new(0, 1.75, 0))
            RunService.Heartbeat:Wait()
            driveSeat:Sit(humanoid)
            RunService.Heartbeat:Wait()
        end
        if driveSeat.Occupant ~= humanoid then
            warn("[MadWheel] Vehicle seat rejected the driver after two staged sit attempts; using on-foot ragdoll.")
            VehicleFactory.destroy(vehicle)
            vehicle, driveSeat = nil, nil
        end
    end

    if RagdollController.EnableRagdoll(character, driveSeat and driveSeat.Occupant == humanoid and driveSeat or nil) then
        DamageController.BindCharacter(character, arena)
        CombatController.Equip(player, character, player:GetAttribute("SelectedWeapon") or "DualSwords")

        local mounted = vehicle and driveSeat and driveSeat.Occupant == humanoid
        if mounted then
            if not RagdollController.SecureMountedDriver(character, driveSeat) then
                warn("[MadWheel] Could not secure mounted driver torso to vehicle")
            end
            activeVehicles[player] = {model = vehicle, config = vehicleConfig}
            vehicle.Destroying:Connect(function()
                local current = activeVehicles[player]
                if current and current.model == vehicle then activeVehicles[player] = nil end
            end)
            DamageController.BindVehicle(vehicle)
            player:SetAttribute("VehicleDestroyed", false)
            player:SetAttribute("VehicleDurability", vehicleConfig.Durability)
            player:SetAttribute("VehicleDurabilityMax", vehicleConfig.Durability)
            character:SetAttribute("MadWheelRagdollMode", "passive")
            character:SetAttribute("MadWheelSpawnReady", true)
            print("[MadWheel] Driver mounted before ragdoll activation: " .. vehicleConfig.DisplayName)
        else
            if vehicle then VehicleFactory.destroy(vehicle) end
            RagdollController.ApplySpawnCollapse(character, player.UserId)
            if ActiveRagdollController.Start(character) then
                character:SetAttribute("MadWheelSpawnReady", true)
            end
        end
    else
        if vehicle then VehicleFactory.destroy(vehicle) end
        warn("[MadWheel] Physical ragdoll activation failed for " .. player.Name)
    end


end

-- Replace the default spawn model with a freshly generated per-player avatar model.
-- AvatarRagdollFactory preserves each player's own avatar appearance on an R15 rig.
loadAvatarRagdollCharacter = function(player)
    if player.Parent ~= Players then return end

    local ok, character = pcall(function()
        return AvatarRagdollFactory.Create(player)
    end)
    if not ok or not character then
        warn(string.format("[MadWheel] Could not create ragdoll avatar for %s (%d): %s",
            player.Name, player.UserId, tostring(character)))
        task.delay(5, function()
            if player.Parent == Players and not player.Character then
                task.spawn(loadAvatarRagdollCharacter, player)
            end
        end)
        return
    end

    character:PivotTo(spawnCFrames[(player.UserId % #spawnCFrames) + 1])
    character.Parent = Workspace
    player.Character = character
    player:SetAttribute("DriverHP", 100)
    player:SetAttribute("Eliminated", false)
    player:SetAttribute("EliminatedAt", nil)
    deathActionPending[player] = nil
    -- Explicit activation is required for this manually-created Character;
    -- CharacterAdded remains as a safe secondary path on Roblox.
    if player:GetAttribute("InLobby") ~= true then
        task.spawn(spawnRagdoll, player, character)
    end
    print(string.format("[MadWheel] Replaced default spawn with player avatar ragdoll model: %s (%d)",
        player.Name, player.UserId))
end

-- Enforce the circular arena boundary so no vehicle or ragdoll can use the outer corners.
RunService.Heartbeat:Connect(function()
    for _, player in ipairs(Players:GetPlayers()) do
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local body = character and (
            character:FindFirstChild("LowerTorso")
            or character:FindFirstChild("Torso")
            or character:FindFirstChild("HumanoidRootPart")
        )
        if humanoid and humanoid.Health > 0 and body then
            local radialDistance = Vector3.new(body.Position.X, 0, body.Position.Z).Magnitude
            if radialDistance >= ARENA_RADIUS - 1.5 or body.Position.Y < -8 then
                humanoid.Health = 0
            end
        end
    end
end)

local function onPlayerAdded(player)
    player:SetAttribute("InLobby", true)
    player:SetAttribute("Eliminated", false)
    player:SetAttribute("DriverHP", 100)
    player:SetAttribute("SelectedVehicle", player:GetAttribute("SelectedVehicle") or VehicleDefinitions.DefaultVehicle)
    local initialVehicleConfig = VehicleDefinitions.get(player:GetAttribute("SelectedVehicle"))
    player:SetAttribute("ActiveSkill", initialVehicleConfig.Skill and initialVehicleConfig.Skill.Name or nil)
    player:SetAttribute("SelectedWeapon", player:GetAttribute("SelectedWeapon") or "DualSwords")
    LoadoutController.Showcase(player)
    player.CharacterAdded:Connect(function(character)
        if player:GetAttribute("InLobby") ~= true then
            task.spawn(spawnRagdoll, player, character)
        end
    end)
    task.spawn(loadAvatarRagdollCharacter, player)
end

requestPlay.OnServerEvent:Connect(function(player)
    if player:GetAttribute("InLobby") ~= true then return end
    local character = player.Character
    if not character or not character.Parent then return end
    player:SetAttribute("InLobby", false)
    LoadoutController.ClearShowcase(player)
    task.spawn(spawnRagdoll, player, character)
end)

deathActionEvent.OnServerEvent:Connect(function(player, action)
    if type(action) ~= "string" then return end
    action = string.lower(action)
    if action ~= "respawn" and action ~= "lobby" then return end
    local character = player.Character
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if not character or not humanoid or humanoid.Health > 0
        or character:GetAttribute("MadWheelDeathHandled") ~= true
        or deathActionPending[player] then
        return
    end

    deathActionPending[player] = true
    player:SetAttribute("Eliminated", false)
    player:SetAttribute("EliminatedAt", nil)
    player:SetAttribute("InLobby", action == "lobby")
    if character then
        character:Destroy()
        player.Character = nil
    end
    if player.Parent == Players then
        task.spawn(loadAvatarRagdollCharacter, player)
    end
end)

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player)
    jumpTimes[player] = nil
    deathActionPending[player] = nil
    if player.Character then ActiveRagdollController.Stop(player.Character) end
    local record = activeVehicles[player]
    if record then VehicleFactory.destroy(record.model); activeVehicles[player] = nil end
    LoadoutController.ClearShowcase(player)
end)
for _, player in ipairs(Players:GetPlayers()) do onPlayerAdded(player) end
print("[MadWheel] Arena + explicit spawn point + active on-foot physics controller ready.")

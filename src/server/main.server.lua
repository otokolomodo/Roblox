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
local RESPAWN_DELAY = 4
local RAGDOLL_SPEED = 22
local DRIVE_RESPONSE = 12
local JUMP_IMPULSE = 42

Players.CharacterAutoLoads = false
local RagdollController = require(script.Parent:WaitForChild("RagdollController"))

local inputEvent = ReplicatedStorage:FindFirstChild("MadWheelRagdollInput")
if not inputEvent then
    inputEvent = Instance.new("RemoteEvent")
    inputEvent.Name = "MadWheelRagdollInput"
    inputEvent.Parent = ReplicatedStorage
end

local driveStates = {}

local function clearDriveState(player)
    local state = driveStates[player]
    if state then
        for _, drive in ipairs(state.bodies) do
            if drive.force then drive.force:Destroy() end
            if drive.attachment then drive.attachment:Destroy() end
        end
    end
    driveStates[player] = nil
end

local function createDriveAssemblies(character, root)
    local drives = {}
    local seen = {}
    for _, object in ipairs(character:GetDescendants()) do
        if object:IsA("BasePart") and object ~= root and object.CanCollide
            and object.Name ~= "MW_RagdollFootCollider"
            and not object:FindFirstAncestorOfClass("Accessory") then
            local body = object.AssemblyRootPart or object
            if not seen[body] then
                seen[body] = true
                local attachment = Instance.new("Attachment")
                attachment.Name = "MW_DriveAttachment"
                attachment.Parent = body
                local force = Instance.new("VectorForce")
                force.Name = "MW_RagdollDrive"
                force.Attachment0 = attachment
                force.RelativeTo = Enum.ActuatorRelativeTo.World
                force.ApplyAtCenterOfMass = true
                force.Force = Vector3.zero
                force.Parent = body
                table.insert(drives, {body = body, attachment = attachment, force = force})
            end
        end
    end
    return drives
end

inputEvent.OnServerEvent:Connect(function(player, action, value)
    local state = driveStates[player]
    if not state then return end
    if action == "move" and typeof(value) == "Vector3" then
        local flat = Vector3.new(value.X, 0, value.Z)
        state.direction = flat.Magnitude > 1 and flat.Unit or flat
    elseif action == "jump" then
        local now = os.clock()
        if now - state.lastJump < 0.65 then return end
        state.lastJump = now
        local character = player.Character
        if not character then return end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {character}
        local grounded = false
        for _, drive in ipairs(state.bodies) do
            if Workspace:Raycast(drive.body.Position, Vector3.new(0, -6, 0), params) then
                grounded = true
                break
            end
        end
        if grounded then
            for _, drive in ipairs(state.bodies) do
                drive.body:ApplyImpulse(Vector3.new(0, drive.body.AssemblyMass * JUMP_IMPULSE, 0))
            end
        end
    end
end)

RunService.Heartbeat:Connect(function()
    for player, state in pairs(driveStates) do
        local valid = true
        for _, drive in ipairs(state.bodies) do
            if not drive.body.Parent or not drive.force.Parent then
                valid = false
                break
            end
        end
        if not valid then
            clearDriveState(player)
            continue
        end

        for _, drive in ipairs(state.bodies) do
            local body = drive.body
            local velocity = body.AssemblyLinearVelocity
            local target = state.direction * RAGDOLL_SPEED
            local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
            local acceleration = (target - horizontal) * DRIVE_RESPONSE
            local force = Vector3.new(acceleration.X, 0, acceleration.Z) * body.AssemblyMass
            if force.Magnitude > 45000 then force = force.Unit * 45000 end
            drive.force.Force = force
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
arenaFloor.CanCollide = true
arenaFloor.CollisionGroup = "Default"
arenaFloor.CanTouch = true
arenaFloor.CanQuery = true
arenaFloor.TopSurface = Enum.SurfaceType.Smooth
arenaFloor.BottomSurface = Enum.SurfaceType.Smooth
arenaFloor.Color = Color3.fromRGB(55, 59, 68)
arenaFloor.Material = Enum.Material.Concrete
arenaFloor.Parent = arena

Lighting.ClockTime = 15
Lighting.Brightness = 2
Lighting.Ambient = Color3.fromRGB(105, 110, 125)
Lighting.OutdoorAmbient = Color3.fromRGB(125, 130, 145)

local spawnCFrames = {}
for index = 1, SPAWN_COUNT do
    local angle = (index - 1) * (2 * math.pi / SPAWN_COUNT)
    local position = Vector3.new(math.cos(angle) * SPAWN_RADIUS, 8, math.sin(angle) * SPAWN_RADIUS)
    table.insert(spawnCFrames, CFrame.lookAt(position, Vector3.new(0, position.Y, 0)))
end

local loadAvatarRagdollCharacter

local function spawnRagdoll(player, character)
    local humanoid = character:WaitForChild("Humanoid", 10)
    local root = character:WaitForChild("HumanoidRootPart", 10)
    if not humanoid or not root or player.Character ~= character then return end
    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false
    humanoid.MaxHealth = 100
    humanoid.Health = 100
    character:PivotTo(spawnCFrames[(player.UserId % #spawnCFrames) + 1])
    RunService.Heartbeat:Wait()
    if player.Character ~= character or humanoid.Health <= 0 then return end

    local groundParams = RaycastParams.new()
    groundParams.FilterType = Enum.RaycastFilterType.Exclude
    groundParams.FilterDescendantsInstances = {character}
    local groundHit = Workspace:Raycast(root.Position, Vector3.new(0, -32, 0), groundParams)
    if not groundHit or groundHit.Instance ~= arenaFloor then
        warn("[MadWheel] Spawn aborted: arena floor raycast did not hit ArenaFloor.")
        return
    end

    local drivePart = character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso")
    if not drivePart then
        warn("[MadWheel] No physical torso found; refusing to drive the massless HumanoidRootPart.")
        return
    end

    if RagdollController.EnableRagdoll(character) then
        local bodies = createDriveAssemblies(character, root)
        if #bodies == 0 then
            warn("[MadWheel] No physical body assemblies available for player drive.")
            return
        end
        driveStates[player] = {bodies = bodies, direction = Vector3.zero, lastJump = 0}
    end

    humanoid.Died:Connect(function()
        clearDriveState(player)
        task.delay(RESPAWN_DELAY, function()
            if player.Parent == Players and player.Character == character then
                character:Destroy()
                task.spawn(loadAvatarRagdollCharacter, player)
            end
        end)
    end)
end

-- Build a fresh R15 model from each player's own avatar description.
-- This replaces the default Player:LoadCharacter() spawn path.
loadAvatarRagdollCharacter = function(player)
    if player.Parent ~= Players then return end

    local descriptionOk, description = pcall(function()
        return Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
    end)
    if not descriptionOk or not description then
        warn(string.format("[MadWheel] Could not load avatar description for %s (%d): %s",
            player.Name, player.UserId, tostring(description)))
        task.delay(5, function()
            if player.Parent == Players and not player.Character then
                task.spawn(loadAvatarRagdollCharacter, player)
            end
        end)
        return
    end

    local modelOk, character = pcall(function()
        return Players:CreateHumanoidModelFromDescriptionAsync(
            description,
            Enum.HumanoidRigType.R15
        )
    end)
    description:Destroy()

    if not modelOk or not character then
        warn(string.format("[MadWheel] Could not build ragdoll avatar model for %s (%d): %s",
            player.Name, player.UserId, tostring(character)))
        task.delay(5, function()
            if player.Parent == Players and not player.Character then
                task.spawn(loadAvatarRagdollCharacter, player)
            end
        end)
        return
    end

    character.Name = player.Name
    character:SetAttribute("MadWheelAvatarUserId", player.UserId)
    character:SetAttribute("MadWheelRagdollModel", true)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid then humanoid.DisplayName = player.DisplayName end
    character:PivotTo(spawnCFrames[(player.UserId % #spawnCFrames) + 1])
    character.Parent = Workspace
    player.Character = character
    print(string.format("[MadWheel] Created per-player R15 ragdoll avatar model: %s (%d)",
        player.Name, player.UserId))
end

local function onPlayerAdded(player)
    player.CharacterAdded:Connect(function(character)
        task.spawn(spawnRagdoll, player, character)
    end)
    task.spawn(loadAvatarRagdollCharacter, player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(clearDriveState)
for _, player in ipairs(Players:GetPlayers()) do onPlayerAdded(player) end
print("[MadWheel] Arena + AJU/legacy physics ragdoll + physical input drive ready.")

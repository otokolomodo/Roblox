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
        local body = character and (character:FindFirstChild("LowerTorso") or character:FindFirstChild("Torso") or character:FindFirstChild("UpperTorso"))
        if not body then return end
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.FilterDescendantsInstances = {character}
        if Workspace:Raycast(body.Position, Vector3.new(0, -6, 0), params) then
            body:ApplyImpulse(Vector3.new(0, body.AssemblyMass * JUMP_IMPULSE, 0))
        end
    end
end)

RunService.Heartbeat:Connect(function()
    for player, state in pairs(driveStates) do
        local body = state.body
        if not body or not body.Parent then
            driveStates[player] = nil
            continue
        end
        local velocity = body.AssemblyLinearVelocity
        local target = state.direction * RAGDOLL_SPEED
        local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
        local acceleration = (target - horizontal) * DRIVE_RESPONSE
        local force = Vector3.new(acceleration.X, 0, acceleration.Z) * body.AssemblyMass
        if force.Magnitude > 45000 then force = force.Unit * 45000 end
        state.force.Force = force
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
        local attachment = Instance.new("Attachment")
        attachment.Name = "MW_DriveAttachment"
        attachment.Parent = drivePart
        local force = Instance.new("VectorForce")
        force.Name = "MW_RagdollDrive"
        force.Attachment0 = attachment
        force.RelativeTo = Enum.ActuatorRelativeTo.World
        force.ApplyAtCenterOfMass = true
        force.Force = Vector3.zero
        force.Parent = drivePart
        driveStates[player] = {body = drivePart, force = force, direction = Vector3.zero, lastJump = 0}
    end

    humanoid.Died:Connect(function()
        driveStates[player] = nil
        task.delay(RESPAWN_DELAY, function()
            if player.Parent == Players and player.Character == character then
                player:LoadCharacter()
            end
        end)
    end)
end

local function onPlayerAdded(player)
    player.CharacterAdded:Connect(function(character)
        task.spawn(spawnRagdoll, player, character)
    end)
    player:LoadCharacter()
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player) driveStates[player] = nil end)
for _, player in ipairs(Players:GetPlayers()) do onPlayerAdded(player) end
print("[MadWheel] Arena + AJU/legacy physics ragdoll + physical input drive ready.")

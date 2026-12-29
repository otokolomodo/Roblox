-- MadWheel first playable vertical slice: empty circular arena + one shared-physics vehicle.
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local VehiclePhysics = require(script.Parent.VehiclePhysics)
local VehicleFactory = require(script.Parent.VehicleFactory)

local ARENA_RADIUS = 100
local SPAWN_RADIUS = 48
local SPAWN_COUNT = 8

local VEHICLE_CONFIG = {
    Name = "PrototypeRider",
    Density = 1.15,
    Acceleration = 34,
    BrakingAcceleration = 48,
    MaxSpeed = 62,
    TurnAcceleration = 24,
    Traction = 1.15,
    Stability = 1,
    Durability = 100,
    BodyColor = Color3.fromRGB(0, 190, 220),
}

local oldArena = Workspace:FindFirstChild("GeneratedArena")
if oldArena then
    oldArena:Destroy()
end

local arena = Instance.new("Folder")
arena.Name = "GeneratedArena"
arena.Parent = Workspace

Lighting.ClockTime = 17
Lighting.Brightness = 2
Lighting.EnvironmentDiffuseScale = 0.35
Lighting.EnvironmentSpecularScale = 0.5
Lighting.Ambient = Color3.fromRGB(95, 105, 135)
Lighting.OutdoorAmbient = Color3.fromRGB(120, 130, 155)

-- A single cylinder is the entire arena: no walls, cover, ramps, or interior props.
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
    local position = Vector3.new(
        math.cos(angle) * SPAWN_RADIUS,
        1.1,
        math.sin(angle) * SPAWN_RADIUS
    )
    local spawnCFrame = CFrame.lookAt(position, Vector3.new(0, position.Y, 0))
    table.insert(spawnPositions, spawnCFrame)

    -- Invisible spawn marker only; it has no collision and does not obstruct the arena.
    local spawnMarker = Instance.new("SpawnLocation")
    spawnMarker.Name = "SpawnMarker" .. index
    spawnMarker.Size = Vector3.new(6, 1, 6)
    spawnMarker.CFrame = CFrame.new(position.X, 0.35, position.Z)
    spawnMarker.Anchored = true
    spawnMarker.Transparency = 1
    spawnMarker.CanCollide = false
    spawnMarker.Neutral = true
    spawnMarker.Duration = 0
    spawnMarker.Parent = arena
end

local vehicles = {}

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
    if not humanoid or not root or humanoid.Health <= 0 then
        return
    end

    destroyPlayerVehicle(player)

    local spawnIndex = (player.UserId % #spawnPositions) + 1
    local spawnCFrame = spawnPositions[spawnIndex]
    root.CFrame = spawnCFrame * CFrame.new(0, 4, 0)

    local model, seat = VehicleFactory.create(player, spawnCFrame, VEHICLE_CONFIG)
    vehicles[player] = {
        model = model,
        seat = seat,
        config = VEHICLE_CONFIG,
    }

    task.wait(0.2)
    if humanoid.Parent and humanoid.Health > 0 and seat.Parent then
        seat:Sit(humanoid)
    end

    humanoid.Died:Connect(function()
        task.delay(2, function()
            destroyPlayerVehicle(player)
        end)
    end)
end

local function onPlayerAdded(player)
    player.CharacterAdded:Connect(function(character)
        task.spawn(spawnPlayerVehicle, player, character)
    end)

    if player.Character then
        task.spawn(spawnPlayerVehicle, player, player.Character)
    end
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(destroyPlayerVehicle)

for _, player in ipairs(Players:GetPlayers()) do
    onPlayerAdded(player)
end

RunService.Heartbeat:Connect(function()
    for player, record in pairs(vehicles) do
        if record.model.Parent and record.seat.Parent then
            VehiclePhysics.applyDrive(record.model, record.seat, record.config)
        end

        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if root and humanoid and humanoid.Health > 0 then
            local flatPosition = Vector3.new(root.Position.X, 0, root.Position.Z)
            if flatPosition.Magnitude > ARENA_RADIUS + 2 or root.Position.Y < -25 then
                humanoid.Health = 0
            end
        end
    end
end)

print("[MadWheel] Flat circular arena and shared-physics prototype vehicles are ready.")

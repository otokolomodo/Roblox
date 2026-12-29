-- MadWheel vertical slice: circular arena + persistent physical character ragdoll.
-- Vehicle, combat, lobby and Raycer systems are deliberately not loaded in this build.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local ARENA_RADIUS = 100
local ARENA_THICKNESS = 4
local SPAWN_RADIUS = 28
local SPAWN_COUNT = 8
local RESPAWN_DELAY = 4

Players.CharacterAutoLoads = false

local RagdollController = require(script.Parent:WaitForChild("RagdollController"))

-- Build the arena before loading any player character. A failure in optional
-- gameplay systems must never leave players spawning into an empty void.
local previousArena = Workspace:FindFirstChild("GeneratedArena")
if previousArena then
    previousArena:Destroy()
end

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
    if not humanoid or not root or player.Character ~= character then
        return
    end

    humanoid.BreakJointsOnDeath = false
    humanoid.RequiresNeck = false
    humanoid.MaxHealth = 100
    humanoid.Health = 100

    local spawnIndex = (player.UserId % #spawnCFrames) + 1
    character:PivotTo(spawnCFrames[spawnIndex])

    -- Let the avatar finish assembling before replacing its Motor6D rig.
    task.wait(0.2)
    if player.Character ~= character or humanoid.Health <= 0 then
        return
    end

    RagdollController.EnableRagdoll(character)

    humanoid.Died:Connect(function()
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
Players.PlayerRemoving:Connect(function() end)

for _, player in ipairs(Players:GetPlayers()) do
    onPlayerAdded(player)
end

print("[MadWheel] Arena floor created; persistent physical ragdoll-only test build loaded.")

-- Server-authoritative 3D prototype bootstrap.
-- The first pass creates a real 3D arena entirely from Roblox Parts.
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local existing = Workspace:FindFirstChild("GeneratedArena")
if existing then
    existing:Destroy()
end

local arena = Instance.new("Folder")
arena.Name = "GeneratedArena"
arena.Parent = Workspace

local function part(name, size, position, color, material)
    local p = Instance.new("Part")
    p.Name = name
    p.Size = size
    p.Position = position
    p.Anchored = true
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    p.Color = color
    p.Material = material or Enum.Material.SmoothPlastic
    p.Parent = arena
    return p
end

Lighting.ClockTime = 17
Lighting.Brightness = 2
Lighting.EnvironmentDiffuseScale = 0.35
Lighting.EnvironmentSpecularScale = 0.5
Lighting.Ambient = Color3.fromRGB(95, 105, 135)
Lighting.OutdoorAmbient = Color3.fromRGB(120, 130, 155)

-- Main platform and perimeter.
part("ArenaFloor", Vector3.new(180, 4, 180), Vector3.new(0, -2, 0),
    Color3.fromRGB(31, 37, 54), Enum.Material.Slate)
for _, spec in ipairs({
    {Vector3.new(180, 18, 4), Vector3.new(0, 7, -90)},
    {Vector3.new(180, 18, 4), Vector3.new(0, 7, 90)},
    {Vector3.new(4, 18, 180), Vector3.new(-90, 7, 0)},
    {Vector3.new(4, 18, 180), Vector3.new(90, 7, 0)},
}) do
    part("PerimeterWall", spec[1], spec[2], Color3.fromRGB(47, 57, 82), Enum.Material.Metal)
end

-- Central raised objective and four cover structures.
part("CoreBase", Vector3.new(34, 3, 34), Vector3.new(0, 1, 0),
    Color3.fromRGB(23, 29, 44), Enum.Material.Metal)
local core = part("EnergyCore", Vector3.new(12, 16, 12), Vector3.new(0, 11, 0),
    Color3.fromRGB(0, 220, 255), Enum.Material.Neon)
core.Shape = Enum.PartType.Ball
core.Size = Vector3.new(12, 12, 12)
for _, x in ipairs({-48, 48}) do
    for _, z in ipairs({-48, 48}) do
        part("CoverBlock", Vector3.new(18, 12, 18), Vector3.new(x, 6, z),
            Color3.fromRGB(67, 78, 105), Enum.Material.Concrete)
        part("CoverCap", Vector3.new(20, 2, 20), Vector3.new(x, 13, z),
            Color3.fromRGB(0, 190, 220), Enum.Material.Neon)
    end
end

-- Four visible spawn pads; Roblox spawns are assigned server-side.
local spawnPositions = {
    Vector3.new(-65, 2, 0), Vector3.new(65, 2, 0),
    Vector3.new(0, 2, -65), Vector3.new(0, 2, 65),
}
for i, pos in ipairs(spawnPositions) do
    local pad = Instance.new("SpawnLocation")
    pad.Name = "ArenaSpawn" .. i
    pad.Size = Vector3.new(12, 1, 12)
    pad.Position = pos
    pad.Anchored = true
    pad.Neutral = true
    pad.Duration = 0
    pad.Color = Color3.fromRGB(0, 190, 220)
    pad.Material = Enum.Material.Neon
    pad.Parent = arena
end

local function placeCharacter(character)
    local root = character:WaitForChild("HumanoidRootPart", 10)
    if not root then return end
    local idx = (Players:GetPlayerFromCharacter(character) and Players:GetPlayerFromCharacter(character).UserId or 1) % #spawnPositions + 1
    root.CFrame = CFrame.new(spawnPositions[idx] + Vector3.new(0, 5, 0))
end

Players.PlayerAdded:Connect(function(player)
    player.CharacterAdded:Connect(placeCharacter)
end)
for _, player in ipairs(Players:GetPlayers()) do
    if player.Character then task.spawn(placeCharacter, player.Character) end
    player.CharacterAdded:Connect(placeCharacter)
end

print("[RobloxGame] GeneratedArena ready: 3D floor, perimeter, cover, energy core, and spawn pads.")

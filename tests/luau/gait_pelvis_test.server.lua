local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules")
local runTest = require(modules:WaitForChild("gait_pelvis_test"))

local arena = Workspace:FindFirstChild("GeneratedArena")
if not arena then
    arena = Instance.new("Folder")
    arena.Name = "GeneratedArena"
    arena.Parent = Workspace
end
local floor = arena:FindFirstChild("ArenaCollisionFloor")
if not floor then
    floor = Instance.new("Part")
    floor.Name = "ArenaCollisionFloor"
    floor.Size = Vector3.new(200, 1, 200)
    floor.Position = Vector3.new(0, -0.5, 0)
    floor.Anchored = true
    floor.CanCollide = true
    floor.Parent = arena
end

local result = runTest()
assert(type(result) == "table" and result.passed == true, "Gait engine test failed")
print(string.format("[GAIT PELVIS TEST PASS] distance=%.2f stanceWidth=%.2f pelvisFraction=%.3f",
    result.moveDistance, result.stanceWidth, result.pelvisFraction))

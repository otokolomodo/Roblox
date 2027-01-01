-- Unsandboxed server-side Roblox Engine regression runner.
-- The sandboxed Open Cloud task collects the result markers through LogService.
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules")

local function ensureTestArena()
    local arena = Workspace:FindFirstChild("GeneratedArena")
    if not arena then
        arena = Instance.new("Folder")
        arena.Name = "GeneratedArena"
        arena.Parent = Workspace
    end
    if not arena:FindFirstChild("ArenaCollisionFloor") then
        local floor = Instance.new("Part")
        floor.Name = "ArenaCollisionFloor"
        floor.Size = Vector3.new(200, 1, 200)
        floor.Position = Vector3.new(0, -0.5, 0)
        floor.Anchored = true
        floor.CanCollide = true
        floor.Parent = arena
    end
end

local tests = {
    {name = "gait", module = modules:WaitForChild("gait_pelvis_test")},
    {name = "weapon", module = modules:WaitForChild("weapon_mass_test")},
}

task.spawn(function()
    task.wait(3)
    ensureTestArena()
    for _, entry in ipairs(tests) do
        local ok, runTest = pcall(require, entry.module)
        if not ok then
            warn("[MADWHEEL ENGINE TEST FAIL] " .. entry.name .. " module load: " .. tostring(runTest))
            continue
        end
        local testOk, result = pcall(runTest)
        if testOk and type(result) == "table" and result.passed == true then
            print("[MADWHEEL ENGINE TEST PASS] " .. entry.name)
        else
            warn("[MADWHEEL ENGINE TEST FAIL] " .. entry.name .. ": " .. tostring(result))
        end
    end
    print("[MADWHEEL ENGINE TEST SUITE FINISHED]")
end)

print("[PHYSICS TEST] Unsandboxed server regression suite scheduled.")

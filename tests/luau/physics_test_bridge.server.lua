-- This script runs unsandboxed on the server. Open Cloud test tasks invoke
-- the sandboxed BindableFunction; its callback executes with server capabilities.
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules")
local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke")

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

bridge.OnInvoke = function(testName)
    print("[MADWHEEL TEST BRIDGE] invoked " .. tostring(testName))
    if testName == "gait" then
        ensureTestArena()
    end
    local moduleName = if testName == "gait" then "gait_pelvis_test"
        elseif testName == "weapon" then "weapon_mass_test"
        else nil
    assert(moduleName, "Unknown MadWheel engine test: " .. tostring(testName))
    local runTest = require(modules:WaitForChild(moduleName))
    local ok, result = pcall(runTest)
    if not ok then
        error("[MADWHEEL ENGINE TEST FAIL] " .. testName .. ": " .. tostring(result))
    end
    assert(type(result) == "table" and result.passed == true,
        "[MADWHEEL ENGINE TEST FAIL] " .. testName .. " did not return passed=true")
    print("[MADWHEEL ENGINE TEST PASS] " .. testName)
    return result
end

bridge:SetAttribute("MadWheelBridgeReady", true)
print("[PHYSICS TEST] Unsandboxed server bridge registered.")

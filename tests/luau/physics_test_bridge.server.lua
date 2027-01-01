-- Unsandboxed callback provider. The BindableFunction is intentionally sandboxed
-- so Open Cloud test scripts can invoke it; this callback runs with this
-- script's unsandboxed capabilities and executes the real production modules.
local ServerScriptService = game:GetService("ServerScriptService")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules")
local tests = {
    gait = require(modules:WaitForChild("gait_pelvis_test")),
    weapon = require(modules:WaitForChild("weapon_mass_test")),
}
local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke")

bridge.OnInvoke = function(testName)
    local test = tests[testName]
    assert(test, "Unknown MadWheel engine test: " .. tostring(testName))
    local ok, result = pcall(test)
    if not ok then
        error("[MADWHEEL ENGINE TEST FAIL] " .. tostring(testName) .. ": " .. tostring(result))
    end
    assert(type(result) == "table" and result.passed == true,
        "[MADWHEEL ENGINE TEST FAIL] " .. tostring(testName) .. " did not return passed=true")
    print("[MADWHEEL ENGINE TEST PASS] " .. tostring(testName))
    return result
end

bridge:SetAttribute("MadWheelBridgeReady", true)
print("[PHYSICS TEST] Unsandboxed production test callback registered.")

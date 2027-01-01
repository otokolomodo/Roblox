-- Roblox Engine regression for physical weapon mass and ragdoll hand grips.
local ServerScriptService = game:GetService("ServerScriptService")

local function expect(condition, message)
    if not condition then
        error("[WEAPON MASS TEST FAILED] " .. message, 2)
    end
end

local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke", 10)
expect(bridge ~= nil, "Production physics bridge is missing")
local deadline = os.clock() + 15
while bridge:GetAttribute("MadWheelBridgeReady") ~= true and os.clock() < deadline do
    task.wait(0.1)
end
expect(bridge:GetAttribute("MadWheelBridgeReady") == true,
    "Production physics bridge did not finish startup")
print("[WEAPON MASS TEST] bridge ready; invoking production test")
local done, ok, result = false, false, nil
task.spawn(function()
    ok, result = pcall(function() return bridge:Invoke("weaponMass") end)
    done = true
end)
local invokeDeadline = os.clock() + 18
while not done and os.clock() < invokeDeadline do task.wait(0.1) end
expect(done, "Physics bridge invocation timed out for weaponMass")
expect(ok, "Physics bridge invocation errored: " .. tostring(result))
expect(type(result) == "table" and result.passed == true,
    "Production weapon mass test did not return a pass result")
expect(result.axeMass > result.swordMass,
    "DualAxes should be heavier than DualSwords")
expect(result.staffMass > result.swordMass,
    "Staff should be heavier than DualSwords")
print(string.format("[WEAPON MASS TEST PASS] swords=%.3f axes=%.3f staff=%.3f",
    result.swordMass, result.axeMass, result.staffMass))
return result

local ServerScriptService = game:GetService("ServerScriptService")
local bridge = ServerScriptService:FindFirstChild("MadWheelPhysicsInvoke")
assert(bridge and bridge:IsA("BindableFunction"), "MadWheel physics bridge is missing")
local result = bridge:Invoke("weapon")
assert(type(result) == "table" and result.passed == true, "Weapon mass engine test failed")
print(string.format("[WEAPON MASS TEST PASS] swords=%.3f axes=%.3f staff=%.3f",
    result.swordMass, result.axeMass, result.staffMass))

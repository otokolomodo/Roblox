local ServerScriptService = game:GetService("ServerScriptService")
local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke", 15)
assert(bridge, "MadWheel physics bridge is missing")
local deadline = os.clock() + 20
while bridge:GetAttribute("MadWheelBridgeReady") ~= true and os.clock() < deadline do
    task.wait(0.1)
end
assert(bridge:GetAttribute("MadWheelBridgeReady") == true, "MadWheel bridge did not become ready")
local result = bridge:Invoke("weapon")
assert(type(result) == "table" and result.passed == true, "Weapon mass engine test failed")
print(string.format("[WEAPON MASS TEST PASS] swords=%.3f axes=%.3f staff=%.3f",
    result.swordMass, result.axeMass, result.staffMass))

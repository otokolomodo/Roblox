local ServerScriptService = game:GetService("ServerScriptService")
local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke", 15)
assert(bridge, "MadWheel physics bridge is missing")
local deadline = os.clock() + 20
while bridge:GetAttribute("MadWheelBridgeReady") ~= true and os.clock() < deadline do
    task.wait(0.1)
end
assert(bridge:GetAttribute("MadWheelBridgeReady") == true, "MadWheel bridge did not become ready")
local result = bridge:Invoke("gait")
assert(type(result) == "table" and result.passed == true, "Gait engine test failed")
print(string.format("[GAIT PELVIS TEST PASS] distance=%.2f stanceWidth=%.2f pelvisFraction=%.3f",
    result.moveDistance, result.stanceWidth, result.pelvisFraction))

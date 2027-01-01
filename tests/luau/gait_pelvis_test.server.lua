local ServerScriptService = game:GetService("ServerScriptService")
local bridge = ServerScriptService:FindFirstChild("MadWheelPhysicsInvoke")
assert(bridge and bridge:IsA("BindableFunction"), "MadWheel physics bridge is missing")
local result = bridge:Invoke("gait")
assert(type(result) == "table" and result.passed == true, "Gait engine test failed")
print(string.format("[GAIT PELVIS TEST PASS] distance=%.2f stanceWidth=%.2f pelvisFraction=%.3f",
    result.moveDistance, result.stanceWidth, result.pelvisFraction))

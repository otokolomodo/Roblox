-- Run the production-module regression directly in the Open Cloud server task.
local ServerScriptService = game:GetService("ServerScriptService")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules", 10)
assert(modules, "MadWheelTestModules folder is missing from the test place")
local runTest = require(modules:WaitForChild("gait_pelvis_test", 10))
assert(type(runTest) == "function", "Gait test module did not return a function")
local result = runTest()
assert(type(result) == "table" and result.passed == true, "Gait test did not return pass")
print(string.format("[GAIT PELVIS TEST PASS] distance=%.2f stanceWidth=%.2f pelvisFraction=%.3f",
    result.moveDistance, result.stanceWidth, result.pelvisFraction))
return result

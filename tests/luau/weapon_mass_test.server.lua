-- Run the production-module regression directly in the Open Cloud server task.
local ServerScriptService = game:GetService("ServerScriptService")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules", 10)
assert(modules, "MadWheelTestModules folder is missing from the test place")
local runTest = require(modules:WaitForChild("weapon_mass_test", 10))
assert(type(runTest) == "function", "Weapon mass test module did not return a function")
local result = runTest()
assert(type(result) == "table" and result.passed == true, "Weapon mass test did not return pass")
print(string.format("[WEAPON MASS TEST PASS] swords=%.3f axes=%.3f staff=%.3f",
    result.swordMass, result.axeMass, result.staffMass))
return result

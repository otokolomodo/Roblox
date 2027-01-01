local ServerScriptService = game:GetService("ServerScriptService")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules")
local runTest = require(modules:WaitForChild("weapon_mass_test"))
local result = runTest()
assert(type(result) == "table" and result.passed == true, "Weapon mass engine test failed")
print(string.format("[WEAPON MASS TEST PASS] swords=%.3f axes=%.3f staff=%.3f",
    result.swordMass, result.axeMass, result.staffMass))

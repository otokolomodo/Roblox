-- Unsandboxed server-side Roblox Engine regression runner.
-- Open Cloud task scripts are sandboxed and cannot require production modules.
-- Run the actual tests here, in the same unsandboxed server context as production.
local ServerScriptService = game:GetService("ServerScriptService")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules")
local tests = {
    {"gait", require(modules:WaitForChild("gait_pelvis_test"))},
    {"weapon", require(modules:WaitForChild("weapon_mass_test"))},
}

task.spawn(function()
    task.wait(3) -- allow the production arena and server modules to initialize
    for _, entry in ipairs(tests) do
        local name, test = entry[1], entry[2]
        local ok, result = pcall(test)
        if ok and type(result) == "table" and result.passed == true then
            print("[MADWHEEL ENGINE TEST PASS] " .. name)
        else
            warn("[MADWHEEL ENGINE TEST FAIL] " .. name .. ": " .. tostring(result))
        end
    end
    print("[MADWHEEL ENGINE TEST SUITE FINISHED]")
end)
print("[PHYSICS TEST] Unsandboxed server-side test suite scheduled.")

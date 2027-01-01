-- Unsandboxed test runner. Open Cloud only writes a request attribute; this
-- server script executes production modules directly, avoiding cross-sandbox
-- BindableFunction:Invoke calls that can remain yielded indefinitely.
local ServerScriptService = game:GetService("ServerScriptService")
local modules = ServerScriptService:WaitForChild("MadWheelTestModules")
local bridge = ServerScriptService:WaitForChild("MadWheelPhysicsInvoke")
local tests = {
    gait = require(modules:WaitForChild("gait_pelvis_test")),
    weapon = require(modules:WaitForChild("weapon_mass_test")),
}
local lastRequest = nil
local running = false

local function handleRequest()
    local request = bridge:GetAttribute("MadWheelTestRequest")
    if type(request) ~= "string" or request == "" or request == lastRequest or running then
        return
    end
    lastRequest = request
    local testName = string.match(request, "^(%a+):")
    local test = tests[testName]
    if not test then
        bridge:SetAttribute("MadWheelTestResult", request .. "|FAIL:Unknown test " .. tostring(testName))
        return
    end

    running = true
    bridge:SetAttribute("MadWheelTestResult", request .. "|RUNNING")
    task.spawn(function()
        local ok, result = pcall(test)
        if ok then
            bridge:SetAttribute("MadWheelTestResult", request .. "|PASS")
            print("[MADWHEEL ENGINE TEST PASS] " .. testName)
        else
            bridge:SetAttribute("MadWheelTestResult", request .. "|FAIL:" .. tostring(result))
            warn("[MADWHEEL ENGINE TEST FAIL] " .. testName .. ": " .. tostring(result))
        end
        running = false
    end)
end

bridge:GetAttributeChangedSignal("MadWheelTestRequest"):Connect(handleRequest)
bridge:SetAttribute("MadWheelBridgeReady", true)
print("[PHYSICS TEST] Unsandboxed direct-module test runner ready.")
handleRequest()

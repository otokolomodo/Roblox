local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local players = Players:GetPlayers()
assert(#players > 0, "[LOBBY PREVIEW FAIL] Rustudio did not create a local player")
local player = players[1]
assert(player:GetAttribute("InLobby") == true,
    "[LOBBY PREVIEW FAIL] Player left lobby before preview capture")

local preview = Workspace:FindFirstChild("MadWheelShowcase_" .. player.UserId)
assert(preview and preview:IsA("Model"),
    "[LOBBY PREVIEW FAIL] Selected vehicle preview is missing from the lobby")
local seat = preview:FindFirstChild("DriveSeat")
assert(seat and seat:IsA("VehicleSeat"),
    "[LOBBY PREVIEW FAIL] Lobby preview has no vehicle seat")
assert(seat.Position.Y > -100,
    "[LOBBY PREVIEW FAIL] Vehicle preview is hidden below the map")

local visibleParts = 0
for _, item in ipairs(preview:GetDescendants()) do
    if item:IsA("BasePart") and item.Transparency < 1 and item.Size.Magnitude > 0.5 then
        visibleParts += 1
    end
end
assert(visibleParts >= 4,
    "[LOBBY PREVIEW FAIL] Vehicle preview has no visible body geometry")
print(string.format("[LOBBY PREVIEW PASS] vehicle=%s visibleParts=%d",
    tostring(preview:GetAttribute("VehicleName")), visibleParts))

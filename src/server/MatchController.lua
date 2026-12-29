-- FFA participant tracking and last-survivor detection. Solo testing never awards a winner.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local MatchController = {}
local alive = {}
local participants = {}

local function aliveCount()
    local count = 0
    for player in pairs(alive) do
        if player.Parent == Players then
            count += 1
        end
    end
    return count
end

function MatchController.Eliminate(player, reason)
    if not alive[player] then
        return
    end
    alive[player] = nil
    player:SetAttribute("Eliminated", true)
    player:SetAttribute("EliminationReason", reason or "Unknown")

    local remaining = aliveCount()
    local totalParticipants = 0
    for _ in pairs(participants) do
        totalParticipants += 1
    end

    if remaining == 1 and totalParticipants >= 2 then
        for survivor in pairs(alive) do
            survivor:SetAttribute("LastSurvivor", true)
            Workspace:SetAttribute("MatchWinnerUserId", survivor.UserId)
            Workspace:SetAttribute("MatchState", "Finished")
        end
    elseif remaining == 0 then
        Workspace:SetAttribute("MatchState", "Finished")
    end
end

function MatchController.OnSpawn(player, humanoid)
    participants[player] = true
    alive[player] = true
    player:SetAttribute("Eliminated", false)
    player:SetAttribute("LastSurvivor", false)
    Workspace:SetAttribute("MatchWinnerUserId", nil)

    if aliveCount() >= 2 then
        Workspace:SetAttribute("MatchState", "Active")
    else
        Workspace:SetAttribute("MatchState", "WaitingForPlayers")
    end

    humanoid.Died:Connect(function()
        MatchController.Eliminate(player, "HP")
    end)
end

function MatchController.CheckBoundary(player, root, arenaRadius)
    if root and Vector3.new(root.Position.X, 0, root.Position.Z).Magnitude > arenaRadius + 2 then
        local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.Health > 0 then
            humanoid.Health = 0
        end
        MatchController.Eliminate(player, "OutOfBounds")
        return true
    end
    return false
end

function MatchController.RemovePlayer(player)
    alive[player] = nil
    participants[player] = nil
end

return MatchController

-- FFA round state, eliminations and last-survivor detection. Solo play never awards a winner.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local MatchController = {}
local alive = {}
local participants = {}
local roundResetScheduled = false

local function aliveCount()
    local count = 0
    for player in pairs(alive) do
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if player.Parent == Players and humanoid and humanoid.Health > 0 then
            count += 1
        else
            alive[player] = nil
            if player.Parent == Players then player:SetAttribute("Eliminated", true) end
        end
    end
    return count
end

local function participantCount()
    local count = 0
    for player in pairs(participants) do
        if player.Parent == Players then count += 1 end
    end
    return count
end

local function scheduleNextRound()
    if roundResetScheduled then return end
    roundResetScheduled = true
    task.delay(10, function()
        -- A new round must not inherit alive/participant entries from the
        -- previous round; lobby characters are not active match participants.
        for player in pairs(alive) do alive[player] = nil end
        for player in pairs(participants) do participants[player] = nil end
        Workspace:SetAttribute("MatchState", "WaitingForPlayers")
        Workspace:SetAttribute("MatchWinnerUserId", nil)
        for _, player in ipairs(Players:GetPlayers()) do
            player:SetAttribute("PendingMatch", false)
            player:SetAttribute("Eliminated", false)
            player:SetAttribute("EliminationReason", nil)
            player:SetAttribute("InLobby", true)
            player:SetAttribute("DriveThrottle", 0)
            player:SetAttribute("DriveSteer", 0)
            player:SetAttribute("DriveBrake", 0)
            player:LoadCharacter()
        end
        roundResetScheduled = false
    end)
end

function MatchController.Eliminate(player, reason)
    if not alive[player] then return end
    alive[player] = nil
    player:SetAttribute("Eliminated", true)
    player:SetAttribute("EliminatedAt", Workspace:GetServerTimeNow())
    player:SetAttribute("DriverHP", 0)
    player:SetAttribute("EliminationReason", reason or "Unknown")

    local remaining = aliveCount()
    local total = participantCount()
    if remaining == 1 and total >= 2 then
        for survivor in pairs(alive) do
            survivor:SetAttribute("LastSurvivor", true)
            Workspace:SetAttribute("MatchWinnerUserId", survivor.UserId)
        end
        Workspace:SetAttribute("MatchState", "Finished")
        scheduleNextRound()
    elseif remaining == 0 then
        Workspace:SetAttribute("MatchWinnerUserId", nil)
        Workspace:SetAttribute("MatchState", "Finished")
        scheduleNextRound()
    end
end

function MatchController.OnSpawn(player, humanoid)
    participants[player] = true
    alive[player] = true
    player:SetAttribute("Eliminated", false)
    player:SetAttribute("LastSurvivor", false)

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
        if humanoid and humanoid.Health > 0 then humanoid.Health = 0 end
        MatchController.Eliminate(player, "OutOfBounds")
        return true
    end
    return false
end

function MatchController.RemovePlayer(player)
    local hadMultipleParticipants = participantCount() >= 2
    alive[player] = nil
    participants[player] = nil
    if Workspace:GetAttribute("MatchState") == "Active" and aliveCount() == 1 and hadMultipleParticipants then
        for survivor in pairs(alive) do
            survivor:SetAttribute("LastSurvivor", true)
            Workspace:SetAttribute("MatchWinnerUserId", survivor.UserId)
        end
        Workspace:SetAttribute("MatchState", "Finished")
        scheduleNextRound()
    end
end

return MatchController

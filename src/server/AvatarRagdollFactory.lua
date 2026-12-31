-- Creates the actual player Character model from that player's Roblox avatar.
-- The returned R15 model is the rig that the ragdoll controller converts to physics.
local Players = game:GetService("Players")

local AvatarRagdollFactory = {}

function AvatarRagdollFactory.Create(player)
    assert(player and type(player.UserId) == "number" and player.UserId > 0,
        "AvatarRagdollFactory requires a valid player UserId")

    local description = Players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
    -- Preserve each player's avatar identity, clothing and accessories, but
    -- normalize body proportions so short/minimum-scale Roblox avatars do not
    -- become visibly undersized in the ragdoll arena.
    description.HeightScale = 1.05
    description.WidthScale = 0.9
    description.DepthScale = 0.9
    description.HeadScale = 0.9
    description.BodyTypeScale = 1
    description.ProportionScale = 1

    local ok, characterOrError = pcall(function()
        return Players:CreateHumanoidModelFromDescriptionAsync(
            description,
            Enum.HumanoidRigType.R15
        )
    end)
    description:Destroy()

    if not ok then
        error(characterOrError)
    end

    local character = characterOrError
    assert(character and character:IsA("Model"), "Roblox did not return an avatar Model")
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    assert(humanoid, "Generated avatar model is missing its Humanoid")

    character.Name = player.Name
    humanoid.DisplayName = player.DisplayName
    character:SetAttribute("MadWheelAvatarUserId", player.UserId)
    character:SetAttribute("MadWheelRagdollModel", true)

    return character
end

return AvatarRagdollFactory

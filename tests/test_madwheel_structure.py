import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]


class ArenaOnlyBuildTests(unittest.TestCase):
    def test_arena_floor_is_created_before_custom_avatar_models_spawn(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        self.assertIn('arenaFloor.Shape = Enum.PartType.Cylinder', source)
        self.assertIn('arenaFloor.Size = Vector3.new(ARENA_THICKNESS, ARENA_RADIUS * 2, ARENA_RADIUS * 2)', source)
        self.assertIn('arenaFloor.CanCollide = false', source)
        self.assertIn('arenaCollisionFloor.Name = "ArenaCollisionFloor"', source)
        self.assertIn('arenaCollisionFloor.CanCollide = true', source)
        self.assertIn('arenaCollisionFloor.Size = Vector3.new(ARENA_RADIUS * 2, ARENA_THICKNESS, ARENA_RADIUS * 2)', source)
        self.assertIn('radialDistance >= ARENA_RADIUS - 1.5', source)
        self.assertLess(source.index('arenaFloor.Parent = arena'), source.index('Players.PlayerAdded:Connect(onPlayerAdded)'))
        self.assertIn('AvatarRagdollFactory.Create(player)', source)
        self.assertNotIn('player:LoadCharacter()', source)
        self.assertIn('ARENA_RADIUS = 100', source)

    def test_player_spawns_above_floor_and_is_converted_to_ragdoll(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        self.assertIn('local SPAWN_HEIGHT = 4.0', source)
        self.assertIn('ArenaBowl.SurfaceHeight(SPAWN_RADIUS) + SPAWN_HEIGHT', source)
        self.assertIn('spawnPoint.Name = "MadWheelSpawnPoint"', source)
        self.assertIn('RagdollController.EnableRagdoll(character)', source)
        self.assertIn('Players.CharacterAutoLoads = false', source)

    def test_lobby_loadout_and_shared_systems_are_in_runtime_tree(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        project = json.loads((ROOT / "default.project.json").read_text())
        serialized = json.dumps(project)
        self.assertIn('VehicleFactory.create', source)
        self.assertIn('VehicleDefinitions.get', source)
        self.assertIn('DamageController.BindVehicle', source)
        self.assertIn('SkillController.Init(activeVehicles)', source)
        self.assertIn('MadWheelShared', serialized)
        self.assertIn('src/client', serialized)
        self.assertIn('src/server', serialized)
        self.assertIn('src/shared', serialized)


    def test_bowl_arena_is_generated_and_vehicle_spawns_follow_the_bowl_profile(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        bowl = (ROOT / "src/server/ArenaBowl.lua").read_text()
        self.assertIn('ArenaBowl.Create(arena)', source)
        self.assertIn('ArenaBowl.SurfaceHeight(SPAWN_RADIUS)', source)
        self.assertIn('local SEGMENTS = 48', bowl)
        self.assertIn('2 * r1 * math.tan(math.pi / SEGMENTS) * 1.08', bowl)
        self.assertIn('function ArenaBowl.SurfaceNormalAt(x, z)', bowl)
        self.assertIn('ArenaBowl.SurfaceNormalAt(vehiclePosition.X, vehiclePosition.Z)', source)
        self.assertIn('local RINGS = 6', bowl)
        self.assertIn('local INNER_RADIUS = 18', bowl)
        self.assertIn('local OUTER_RADIUS = 100', bowl)
        self.assertIn('Instance.new("WedgePart")', bowl)
        self.assertIn('wedge.Anchored = true', bowl)

    def test_play_spawns_selected_raycer_vehicle_and_keeps_driver_ragdoll_passive(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        damage = (ROOT / "src/server/DamageController.lua").read_text()
        self.assertIn('VehicleDefinitions.get(selectedVehicle)', source)
        self.assertIn('VehicleFactory.create(player', source)
        self.assertIn('vehicleConfig.SeatOffsetY - SPAWN_HEIGHT', source)
        factory = (ROOT / "src/server/VehicleFactory.lua").read_text()
        skill = (ROOT / "src/server/SkillController.lua").read_text()
        self.assertIn('if not isPreview and CREATOR_STORE_ASSETS[name]', factory)
        self.assertIn('local unavailableAssetTemplates = {}', factory)
        self.assertIn('if unavailableAssetTemplates[vehicleName] then return nil end', factory)
        self.assertIn('local wheelGroundParams = RaycastParams.new()', factory)
        self.assertIn('wheelGroundParams.FilterDescendantsInstances = bowlSurface and {bowlSurface} or {}', factory)
        self.assertIn('ground.Position + ground.Normal * wheelRadius', factory)
        self.assertIn('visualRoot.CFrame = driveSeat.CFrame * CFrame.new(0, -config.SeatOffsetY, 0)', factory)
        self.assertIn('local function attachBowlSurfaceAlignment(model, driveSeat, config)', factory)
        self.assertNotIn('align.ApplyAtCenterOfMass', factory)
        self.assertIn('support.ApplyAtCenterOfMass = true', factory)
        raycer = (ROOT / "src/shared/Raycer/initModule.lua").read_text()
        self.assertIn('wheel.rest = frame:PointToObjectSpace(wheel.motor.C0.Position)', raycer)
        self.assertIn('ArenaBowl.SurfaceNormalAt(position.X, position.Z)', factory)
        self.assertIn('local upright = driveSeat.CFrame.UpVector:Dot(normal) >= 0.2', factory)
        self.assertIn('BowlSurfaceSupport', factory)
        self.assertIn('heightTarget = ArenaBowl.SurfaceHeight', factory)
        self.assertIn('heightError * 14 - verticalSpeed * 7', factory)
        self.assertIn('heightError <= 0 and verticalSpeed > 14', factory)
        self.assertNotIn('hasGroundContact', factory)
        self.assertIn('SurfaceAlignDisabledUntil', factory)
        self.assertIn('SurfaceAlignDisabledUntil', skill)
        self.assertIn('SurfaceAlignDisabledUntil", now + 1.25', skill)
        self.assertIn('ground.Instance:IsDescendantOf(arena)', skill)
        self.assertNotIn('ground.Instance.Name == "ArenaFloor"', skill)
        self.assertIn('targetSize.Y * 0.5', factory)
        self.assertIn('driveSeat:Sit(humanoid)', source)
        self.assertLess(source.index('driveSeat:Sit(humanoid)'), source.index('RagdollController.EnableRagdoll(character)'))
        self.assertIn('vehicle.Destroying:Connect', source)
        self.assertIn('character:SetAttribute("MadWheelRagdollMode", "passive")', source)
        self.assertIn('ActiveRagdollController.Start(character)', damage)
        self.assertIn('character:SetAttribute("MadWheelRagdollMode", "active")', damage)

    def test_lobby_creates_and_refreshes_the_selected_vehicle_preview(self):
        loadout = (ROOT / "src/server/LoadoutController.lua").read_text()
        server = (ROOT / "src/server/main.server.lua").read_text()
        self.assertIn('function LoadoutController.Showcase(player)', loadout)
        self.assertIn('previewSpawnCFrame(player, config)', loadout)
        self.assertIn('if player:GetAttribute("InLobby") ~= true then return end', loadout)
        self.assertIn('model:Destroy()', loadout)
        self.assertIn('ArenaBowl.SurfaceHeight(radius) + config.SeatOffsetY', loadout)
        self.assertIn('ArenaBowl.SurfaceNormalAt(position.X, position.Z)', loadout)
        self.assertIn('ArenaBowl.SurfaceNormalAt(vehiclePosition.X, vehiclePosition.Z)', server)
        self.assertNotIn('CFrame.new(0, -1000, 0)', loadout)
        self.assertIn('player.CharacterAdded:Connect', loadout)
        self.assertIn('LoadoutController.ClearShowcase(player)', server)
        self.assertIn('refreshShowcase(player, vehicleName)', loadout)
        self.assertIn('LoadoutController.Showcase(player)', server)

    def test_raycer_default_config_uses_the_sibling_module_reference(self):
        raycer = (ROOT / "src/shared/Raycer/initModule.lua").read_text()
        self.assertIn('const defaultConfigModule = script.Parent:WaitForChild("DefaultConfig")', raycer)
        self.assertIn('module == defaultConfigModule', raycer)
        self.assertNotIn('script.DefaultConfig', raycer)

    def test_rustudio_visual_playtest_enters_live_match_and_checks_vehicle(self):
        workflow = (ROOT / ".github/workflows/rustudio-playtest.yml").read_text()
        probe = (ROOT / "tests/luau/rustudio_live_gameplay_probe.server.lua").read_text()
        self.assertIn('--click 106,674@1.2', workflow)
        self.assertIn('--shots 1,2,4,7,10,13,15', workflow)
        lobby_probe = (ROOT / "tests/luau/rustudio_lobby_preview_probe.server.lua").read_text()
        self.assertIn('LOBBY PREVIEW PASS', lobby_probe)
        live_probe = (ROOT / "tests/luau/rustudio_live_gameplay_probe.server.lua").read_text()
        self.assertIn('deckVerticalSize', live_probe)
        self.assertIn('preview:GetDescendants()', lobby_probe)
        self.assertIn('rustudio_live_gameplay_probe.server.lua@4', workflow)
        self.assertIn('player:GetAttribute("InLobby") == false', probe)
        self.assertIn('seat.Occupant == humanoid', probe)
        self.assertIn('MadWheelRagdoll', probe)
        self.assertIn('for _, name in ipairs({"FL", "FR", "RL", "RR"})', probe)

    def test_debug_ragdoll_toggle_is_not_exposed_in_player_hud(self):
        source = (ROOT / "src/client/RagdollClient.client.lua").read_text()
        self.assertIn('debugFloppyButton.Visible = false', source)
        self.assertIn('camera.CameraSubject = seat', source)
        self.assertIn('MadWheelRagdollMode', source)

    def test_vehicle_skill_is_exposed_to_mobile_action_button(self):
        loadout = (ROOT / "src/server/LoadoutController.lua").read_text()
        server = (ROOT / "src/server/main.server.lua").read_text()
        controls = (ROOT / "src/client/CombatControls.client.lua").read_text()
        self.assertIn('player:SetAttribute("ActiveSkill", vehicleConfig.Skill and vehicleConfig.Skill.Name or nil)', loadout)
        self.assertIn('player:SetAttribute("ActiveSkill", initialVehicleConfig.Skill and initialVehicleConfig.Skill.Name or nil)', server)
        self.assertIn('player:GetAttribute("ActiveSkill") ~= nil', controls)

if __name__ == "__main__":
    unittest.main()

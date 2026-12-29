import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SERVER = ROOT / "src/server"
CLIENT = ROOT / "src/client"
SHARED = ROOT / "src/shared"


def read_source(path):
    if not path.exists():
        raise AssertionError(f"Expected implementation file is missing: {path.relative_to(ROOT)}")
    return path.read_text()


class RaycerFrameworkTests(unittest.TestCase):
    def test_raycer_is_the_only_runtime_vehicle_physics_system(self):
        raycer = read_source(SHARED / "Raycer.lua")
        main = read_source(SERVER / "main.server.lua")
        factory = read_source(SERVER / "VehicleFactory.lua")
        self.assertIn("Raycer.new(model):Init()", factory)
        self.assertIn("Raycer.initClient()", read_source(CLIENT / "RaycerBootstrap.client.lua"))
        self.assertIn("InputActionType.Direction2D", raycer)
        self.assertIn("Enum.KeyCode.Thumbstick1", raycer)
        self.assertIn("VectorForce", raycer)
        self.assertIn("Torque", raycer)
        self.assertIn("workspace:Raycast", raycer)
        self.assertNotIn("VehiclePhysics", main)
        self.assertNotIn("DriveVehicle", main)

    def test_each_vehicle_uses_raycer_per_car_tuning(self):
        definitions = read_source(SERVER / "VehicleDefinitions.lua")
        factory = read_source(SERVER / "VehicleFactory.lua")
        raycer = read_source(SHARED / "Raycer.lua")
        for name in ("Wheelchair", "Dumpster", "Lawnmower", "GamingChair", "SittingCloset", "ShoppingCart"):
            with self.subTest(vehicle=name):
                self.assertTrue((SHARED / "RaycerConfigs" / f"{name}.lua").exists())
        for key in ("MAX_SPEED", "ACCELERATION", "BRAKE_DECELERATION", "GRIP", "SLIP_RATE",
                    "SUSPENSION_TRAVEL", "SUSPENSION_FREQUENCY", "SUSPENSION_DAMPING"):
            self.assertIn(key, raycer)
        self.assertIn('configFolder:FindFirstChild(configModuleName)', factory)
        self.assertIn("WheelRadius", definitions)
        self.assertIn("WheelWidth", definitions)

    def test_raycer_vehicle_model_contract_is_complete(self):
        factory = read_source(SERVER / "VehicleFactory.lua")
        self.assertIn('Instance.new("VehicleSeat")', factory)
        self.assertIn('driveSeat.Name = "DriveSeat"', factory)
        self.assertIn('wheels.Name = "Wheels"', factory)
        self.assertIn('body.Name = "Body"', factory)
        for wheel in ("FL", "FR", "RL", "RR"):
            self.assertIn(f'name = "{wheel}"', factory)
        self.assertIn('configObject.Name = "Config"', factory)
        self.assertIn('model.PrimaryPart = driveSeat', factory)
        self.assertIn('model.Parent = workspace', factory)

    def test_raycer_adapter_preserves_madwheel_skills(self):
        raycer = read_source(SHARED / "Raycer.lua")
        skills = read_source(SERVER / "SkillController.lua")
        damage = read_source(SERVER / "DamageController.lua")
        for attribute in ("TurboUntil", "DriftUntil", "SlipperyUntil", "WheelieGuardUntil"):
            self.assertIn(attribute, raycer)
        self.assertIn("gripMultiplier", raycer)
        self.assertIn("totalTorque += frame.RightVector * mass * 8", raycer)
        self.assertIn("Raycast", skills)
        self.assertIn('wheelFolder:FindFirstChild(suffix)', skills)
        self.assertIn("DamageVehicle", damage)


class GameplayContractTests(unittest.TestCase):
    def test_six_vehicle_roster_and_abilities_remain_configurable(self):
        definitions = read_source(SERVER / "VehicleDefinitions.lua")
        for name in ("Wheelchair", "TrashCan", "Lawnmower", "GamingChair", "SittingCloset", "ShoppingCart"):
            self.assertIn(name, definitions)
        for skill in ("WheelieGuard", "Jump", "Turbo", "WaterSpill", "Drift"):
            self.assertIn(skill, definitions)
        self.assertIn("Cooldown = 8", definitions)
        self.assertIn("ActiveDuration = 6", definitions)

    def test_driver_is_seated_before_persistent_ragdoll_conversion(self):
        main = read_source(SERVER / "main.server.lua")
        ragdoll = read_source(SERVER / "RagdollController.lua")
        self.assertIn("seat:Sit(humanoid)", main)
        self.assertLess(main.index("seat:Sit(humanoid)"), main.index("RagdollController.EnableRagdoll(character)"))
        self.assertIn("BallSocketConstraint", ragdoll)
        self.assertIn("PlatformStand = true", ragdoll)
        self.assertIn("SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)", ragdoll)
        self.assertIn("SetStateEnabled(Enum.HumanoidStateType.Jumping, false)", ragdoll)
        self.assertNotIn("function RagdollController.Recover", ragdoll)

    def test_vehicle_and_driver_damage_are_independent(self):
        damage = read_source(SERVER / "DamageController.lua")
        self.assertIn('vehicle:GetAttribute("Durability")', damage)
        self.assertIn("humanoid:TakeDamage", damage)
        self.assertIn("VehicleFactory.destroy", damage)
        self.assertIn("RagdollController.ReleaseFromVehicle(character)", damage)
        self.assertIn("AssemblyLinearVelocity", damage)
        self.assertIn("ImpactThreshold", damage)

    def test_combat_loadout_and_match_flow_remain_present(self):
        combat = read_source(SERVER / "CombatController.lua")
        for token in ("DualSwords", "DualAxes", "Staff", "Lasso", "RopeConstraint", "ApplyImpulse"):
            self.assertIn(token, combat)
        loadout_server = read_source(SERVER / "LoadoutController.lua")
        loadout_client = read_source(CLIENT / "Loadout.client.lua")
        self.assertIn("OnServerEvent", loadout_server)
        self.assertIn("FireServer", loadout_client)
        self.assertIn("CharacterPreview", loadout_client)
        match = read_source(SERVER / "MatchController.lua")
        self.assertIn("LastSurvivor", match)
        self.assertIn("scheduleNextRound", match)

    def test_lobby_play_flow_and_arena_contract_remain_present(self):
        main = read_source(SERVER / "main.server.lua")
        lobby = read_source(CLIENT / "Lobby.client.lua")
        self.assertIn("Players.CharacterAutoLoads = false", main)
        self.assertIn('"RequestPlay"', main)
        self.assertIn("requestPlay.OnServerEvent", main)
        self.assertIn("ARENA_RADIUS = 100", main)
        self.assertIn("LobbyScene", main)
        self.assertIn("CameraType.Custom", lobby)


class MobileControlTests(unittest.TestCase):
    def test_raycer_uses_one_left_stick_and_camera_lock_is_separate(self):
        raycer = read_source(SHARED / "Raycer.lua")
        controls = read_source(CLIENT / "VehicleControls.client.lua")
        self.assertIn("Enum.KeyCode.Thumbstick1", raycer)
        self.assertIn("drive.Y", raycer)
        self.assertIn("drive.X", raycer)
        self.assertIn('Name = "CameraLockToggle"', controls)
        self.assertIn('SetAttribute("DriveCameraLock"', controls)
        self.assertIn('GetAttribute("DriveCameraLock") == true', raycer)
        self.assertIn('Name = "MovementJoystick"', controls)
        self.assertIn("MadWheelTouchX", controls)
        self.assertIn("MadWheelTouchY", controls)
        self.assertIn("GuiService.TouchControlsEnabled = not active", controls)
        self.assertNotIn('makeButton("gas"', controls)
        self.assertNotIn('makeButton("brake"', controls)


class VisualAssetTests(unittest.TestCase):
    def test_vehicle_creator_store_visuals_and_required_silhouettes_remain(self):
        factory = read_source(SERVER / "VehicleFactory.lua")
        for asset_id in ("136484762793914", "5018305314", "404730882", "9435226454", "961375507", "14425133205"):
            self.assertIn(asset_id, factory)
        self.assertIn("AssetService:LoadAssetAsync(assetId)", factory)
        self.assertIn("InsertService:LoadAsset(assetId)", factory)
        self.assertIn("PortaPottyCabin", factory)
        self.assertIn("PushMowerDeck", factory)
        self.assertIn("DumpsterBody", factory)


if __name__ == "__main__":
    unittest.main()

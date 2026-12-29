import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]


class MadWheelArenaContractTests(unittest.TestCase):
    def test_arena_is_a_flat_circular_platform(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        self.assertIn("arenaFloor.Shape = Enum.PartType.Cylinder", source)
        self.assertIn("arenaFloor.Size = Vector3.new(4, ARENA_RADIUS * 2, ARENA_RADIUS * 2)", source)
        self.assertIn("ARENA_RADIUS = 100", source)

    def test_old_obstacle_geometry_is_removed(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        for forbidden in ("PerimeterWall", "CoreBase", "EnergyCore", "CoverBlock", "CoverCap"):
            with self.subTest(forbidden=forbidden):
                self.assertNotIn(forbidden, source)

    def test_spawn_points_are_spread_around_arena(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        self.assertIn("spawnPositions", source)
        self.assertGreaterEqual(source.count("Vector3.new("), 4)


class MadWheelVehicleContractTests(unittest.TestCase):
    def test_vehicle_uses_raycer_framework_and_single_stick_input(self):
        factory = (ROOT / "src/server/VehicleFactory.lua").read_text()
        raycer = (ROOT / "src/shared/Raycer.lua").read_text()
        controls = (ROOT / "src/client/VehicleControls.client.lua").read_text()
        self.assertIn('Instance.new("VehicleSeat")', factory)
        self.assertIn('Raycer.new(model):Init()', factory)
        self.assertIn('wheels.Name = "Wheels"', factory)
        self.assertIn('body.Name = "Body"', factory)
        self.assertIn("Enum.KeyCode.Thumbstick1", raycer)
        self.assertIn("MadWheelTouchX", raycer)
        self.assertIn("MadWheelTouchY", raycer)
        self.assertIn("VectorForce", raycer)
        self.assertIn("workspace:Raycast", raycer)
        self.assertIn('Name = "MovementJoystick"', controls)
        self.assertIn('Name = "CameraLockToggle"', controls)
        self.assertFalse((ROOT / "src/server/VehiclePhysics.lua").exists())

    def test_vehicle_spawn_and_ragdoll_mount_are_wired(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        self.assertIn("VehicleFactory.create", source)
        self.assertIn("seat:Sit(humanoid)", source)
        self.assertIn("RagdollController.EnableRagdoll", source)
        self.assertIn("RunService.Heartbeat", source)


class RobloxReleaseSafetyTests(unittest.TestCase):
    def test_save_workflow_targets_unpublished_saved_version(self):
        workflow = (ROOT / ".github/workflows/save-place.yml").read_text()
        self.assertIn("Save Place to Roblox (unpublished)", workflow)
        self.assertIn("versionType=Saved", workflow)
        self.assertNotIn("versionType=Published", workflow)


if __name__ == "__main__":
    unittest.main()

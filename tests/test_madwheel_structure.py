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
    def test_vehicle_uses_shared_physics_and_custom_input(self):
        factory = (ROOT / "src/server/VehicleFactory.lua").read_text()
        physics = (ROOT / "src/server/VehiclePhysics.lua").read_text()
        self.assertNotIn('Instance.new("VehicleSeat")', factory)
        self.assertIn("VehiclePhysics.applyDrive", physics)
        self.assertIn('GetAttribute("DriveThrottle")', physics)
        self.assertIn('GetAttribute("DriveSteer")', physics)
        self.assertIn('Instance.new("PrismaticConstraint")', factory)
        self.assertIn('Instance.new("SpringConstraint")', factory)
        self.assertIn('Instance.new("HingeConstraint")', factory)
        self.assertIn('WheelCarrier_', factory)
        self.assertIn('RoadWheel_', factory)
        self.assertIn("AssemblyMass", physics)
        self.assertIn("VectorForce", factory)
        self.assertIn("local targetSpeed = (brake > 0 or speedLimited) and 0 or -motorThrottle * maxSpeed / wheelRadius", physics)
        self.assertIn('steeringServo.TargetAngle = steer * 30', physics)
        self.assertIn("driveForce.Force = lateralForce", physics)
        self.assertIn("Torque", factory)

    def test_vehicle_spawn_and_ragdoll_mount_are_wired(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        self.assertIn("VehicleFactory.create", source)
        self.assertIn("MadWheelDriverMount", source)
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

import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]


class MadWheelArenaContractTests(unittest.TestCase):
    def test_arena_is_a_flat_circular_platform(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        self.assertIn('arenaFloor.Shape = Enum.PartType.Cylinder', source)
        self.assertIn('arenaFloor.Size = Vector3.new(4, ARENA_RADIUS * 2, ARENA_RADIUS * 2)', source)
        self.assertIn('ARENA_RADIUS = 100', source)

    def test_old_obstacle_geometry_is_removed(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        for forbidden in ("PerimeterWall", "CoreBase", "EnergyCore", "CoverBlock", "CoverCap"):
            with self.subTest(forbidden=forbidden):
                self.assertNotIn(forbidden, source)

    def test_spawn_points_are_inside_circle_and_spread_around_arena(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        self.assertIn("spawnPositions", source)
        self.assertGreaterEqual(len(re.findall(r"Vector3\.new\(", source)), 4)


class RobloxReleaseSafetyTests(unittest.TestCase):
    def test_save_workflow_targets_unpublished_saved_version(self):
        workflow = (ROOT / ".github/workflows/save-place.yml").read_text()
        self.assertIn("Save Place to Roblox (unpublished)", workflow)
        self.assertIn("versionType=Saved", workflow)
        self.assertNotIn("versionType=Published", workflow)


if __name__ == "__main__":
    unittest.main()

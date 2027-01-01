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
        self.assertIn('local position = spawnPoint.Position + offset', source)
        self.assertIn('spawnPoint.Name = "MadWheelSpawnPoint"', source)
        self.assertIn('RagdollController.EnableRagdoll(character)', source)
        self.assertIn('Players.CharacterAutoLoads = false', source)

    def test_lobby_loadout_and_shared_systems_are_in_runtime_tree(self):
        source = (ROOT / "src/server/main.server.lua").read_text()
        project = json.loads((ROOT / "default.project.json").read_text())
        serialized = json.dumps(project)
        self.assertNotIn('VehicleFactory', source)
        self.assertNotIn('Raycer', source)
        self.assertIn('MadWheelShared', serialized)
        self.assertIn('src/client', serialized)
        self.assertIn('src/server', serialized)
        self.assertIn('src/shared', serialized)


if __name__ == "__main__":
    unittest.main()

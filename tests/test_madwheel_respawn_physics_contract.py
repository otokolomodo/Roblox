import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SERVER = ROOT / "src/server"
CLIENT = ROOT / "src/client"
TUNES = ROOT / "src/shared/RaycerConfigs"


class MadWheelRespawnAndPhysicsContractTests(unittest.TestCase):
    def test_death_action_protocol_is_case_insensitive_and_clears_elimination_state(self):
        source = (SERVER / "main.server.lua").read_text()
        self.assertIn('string.lower(action)', source)
        self.assertIn('player:SetAttribute("Eliminated", false)', source)
        self.assertIn('player:SetAttribute("DriverHP", 100)', source)
        self.assertIn('player:SetAttribute("EliminatedAt", nil)', source)

    def test_server_auto_respawns_after_ten_seconds_if_no_choice_is_made(self):
        source = (SERVER / "main.server.lua").read_text()
        self.assertIn('task.delay(10, function()', source)
        self.assertIn('player:GetAttribute("Eliminated") ~= true or deathActionPending[player]', source)
        self.assertIn('task.spawn(loadAvatarRagdollCharacter, player)', source)

    def test_only_one_death_screen_owns_respawn_and_lobby_actions(self):
        ragdoll_client = (CLIENT / "RagdollClient.client.lua").read_text()
        death_screen = (CLIENT / "DeathScreen.client.lua").read_text()
        self.assertNotIn('deathGui.Name = "MadWheelDeathScreen"', ragdoll_client)
        self.assertIn('actionRemote:FireServer("respawn")', death_screen)
        self.assertIn('actionRemote:FireServer("lobby")', death_screen)

    def test_vehicle_definitions_publish_distinct_physics_stats(self):
        definitions = (SERVER / "VehicleDefinitions.lua").read_text()
        for field in ("TopSpeed", "Acceleration", "Braking", "Steering", "Grip", "Stability", "ImpactResistance"):
            self.assertIn(field, definitions)
        for vehicle in ("Wheelchair", "TrashCan", "Lawnmower", "GamingChair", "SittingCloset", "ShoppingCart"):
            self.assertIn(vehicle + " = {", definitions)

    def test_vehicle_collision_damage_uses_effective_mass_and_impact_energy(self):
        damage = (SERVER / "DamageController.lua").read_text()
        self.assertIn("effectiveMass", damage)
        self.assertIn("impactEnergy", damage)
        self.assertIn("ImpactResistance", damage)

    def test_vehicle_collision_damage_ignores_its_own_driver(self):
        damage = (SERVER / "DamageController.lua").read_text()
        self.assertIn("hitDriverId == ownDriverId", damage)
        self.assertIn('otherModel:GetAttribute("DriverUserId") == driverUserId', damage)

    def test_vehicle_mass_and_stats_are_exposed_as_runtime_attributes(self):
        factory = (SERVER / "VehicleFactory.lua").read_text()
        for attribute in ("VehicleMass", "VehicleTopSpeed", "VehicleAcceleration", "VehicleBraking",
                          "VehicleSteering", "VehicleGrip", "VehicleStability", "VehicleImpactResistance"):
            self.assertIn(attribute, factory)

    def test_vehicle_stability_stat_changes_physical_roll_damping(self):
        raycer = (ROOT / "src/shared/Raycer/initModule.lua").read_text()
        defaults = (ROOT / "src/shared/Raycer/DefaultConfig.lua").read_text()
        self.assertIn("config.STABILITY", raycer)
        self.assertIn("STABILITY = 0.85", defaults)
        for tune in ("Wheelchair.lua", "Dumpster.lua", "Lawnmower.lua", "GamingChair.lua",
                     "SittingCloset.lua", "ShoppingCart.lua"):
            self.assertIn("STABILITY =", (TUNES / tune).read_text())


if __name__ == "__main__":
    unittest.main()

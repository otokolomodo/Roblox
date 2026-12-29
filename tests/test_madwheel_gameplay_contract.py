import pathlib
import re
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SERVER = ROOT / "src/server"
CLIENT = ROOT / "src/client"


class VehicleRosterTests(unittest.TestCase):
    def test_all_six_vehicle_definitions_share_the_common_physics_contract(self):
        source = (SERVER / "VehicleDefinitions.lua").read_text()
        for vehicle in ("Wheelchair", "TrashCan", "Lawnmower", "GamingChair", "SittingCloset", "ShoppingCart"):
            with self.subTest(vehicle=vehicle):
                self.assertIn(vehicle, source)
        for field in ("Mass", "Acceleration", "MaxSpeed", "TurnAcceleration", "Traction", "Durability", "Skill"):
            with self.subTest(field=field):
                self.assertIn(field, source)

    def test_vehicle_skills_and_cooldowns_match_the_design(self):
        source = (SERVER / "VehicleDefinitions.lua").read_text()
        for skill in ("WheelieGuard", "Jump", "Turbo", "WaterSpill", "Drift"):
            with self.subTest(skill=skill):
                self.assertIn(skill, source)
        self.assertIn("Cooldown = 8", source)
        self.assertIn("ActiveDuration = 6", source)


class IndependentDamageTests(unittest.TestCase):
    def test_vehicle_durability_and_driver_health_are_separate(self):
        source = (SERVER / "DamageController.lua").read_text()
        self.assertIn("vehicle:GetAttribute(\"Durability\")", source)
        self.assertIn("humanoid:TakeDamage", source)
        self.assertIn("VehicleFactory.destroy", source)
        self.assertIn("DriverUserId", source)

    def test_impact_damage_is_velocity_based_and_rate_limited(self):
        source = (SERVER / "DamageController.lua").read_text()
        self.assertIn("AssemblyLinearVelocity", source)
        self.assertIn("ImpactThreshold", source)
        self.assertIn("lastHitAt", source)


class RagdollTests(unittest.TestCase):
    def test_driver_ragdoll_uses_ball_socket_constraints(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn("BallSocketConstraint", source)
        self.assertIn("Motor6D", source)
        self.assertIn("EnableRagdoll", source)


class CombatTests(unittest.TestCase):
    def test_melee_loadouts_are_physical_and_lasso_uses_rope_constraint(self):
        source = (SERVER / "CombatController.lua").read_text()
        for weapon in ("DualSwords", "DualAxes", "Staff", "Lasso"):
            with self.subTest(weapon=weapon):
                self.assertIn(weapon, source)
        self.assertIn("Touched", source)
        self.assertIn("RopeConstraint", source)
        self.assertIn("ApplyImpulse", source)

    def test_loadout_selection_is_server_validated(self):
        server = (SERVER / "LoadoutController.lua").read_text()
        client = (CLIENT / "Loadout.client.lua").read_text()
        self.assertIn("OnServerEvent", server)
        self.assertIn("FireServer", client)
        self.assertIn("VehicleDefinitions", server)
        self.assertIn("DualSwords", server)
        self.assertIn("Lasso", server)


class SkillAndMatchTests(unittest.TestCase):
    def test_vehicle_skills_have_server_cooldown_and_effects(self):
        source = (SERVER / "SkillController.lua").read_text()
        self.assertIn("OnServerEvent", source)
        self.assertIn("cooldownUntil", source)
        self.assertIn("WaterSpill", source)
        self.assertIn("WheelieGuard", source)
        self.assertIn("Drift", source)

    def test_match_eliminates_on_hp_or_out_of_bounds_and_tracks_winner(self):
        source = (SERVER / "MatchController.lua").read_text()
        self.assertIn("Humanoid.Died", source)
        self.assertIn("ARENA_RADIUS", source)
        self.assertIn("LastSurvivor", source)


if __name__ == "__main__":
    unittest.main()

import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SERVER = ROOT / "src/server"
CLIENT = ROOT / "src/client"


class PhysicalRagdollTests(unittest.TestCase):
    def test_ragdoll_replaces_motor6d_with_ball_sockets(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('Instance.new("BallSocketConstraint")', source)
        self.assertIn('joint.Enabled = false', source)
        self.assertIn('Instance.new("NoCollisionConstraint")', source)
        self.assertIn('humanoid:ChangeState(Enum.HumanoidStateType.Physics)', source)

    def test_ragdoll_disables_animation_and_prevents_getting_up(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('animate.Disabled = true', source)
        self.assertIn('humanoid.PlatformStand = true', source)
        self.assertIn('SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)', source)
        self.assertNotIn('function RagdollController.Recover', source)

    def test_r6_and_r15_joint_names_are_supported(self):
        source = (SERVER / "RagdollController.lua").read_text()
        for name in ('RootJoint', 'Left Shoulder', 'LeftShoulder', 'LeftHip', 'LeftKnee', 'Waist'):
            if name == 'Left Shoulder':
                self.assertIn('gsub("%s+", "")', source)
            else:
                self.assertIn(name, source)

    def test_client_disables_animate_and_keeps_humanoid_camera(self):
        source = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('animate.Disabled = true', source)
        self.assertIn('camera.CameraSubject = humanoid', source)


if __name__ == "__main__":
    unittest.main()

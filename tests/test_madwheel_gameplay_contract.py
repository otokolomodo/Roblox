import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SERVER = ROOT / "src/server"
CLIENT = ROOT / "src/client"


class PhysicalRagdollTests(unittest.TestCase):
    def test_every_motor_is_replaced_by_physical_ball_socket(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('Instance.new("BallSocketConstraint")', source)
        self.assertIn('motor:Destroy()', source)
        self.assertIn('socket.RigidityEnabled = false', source)
        self.assertIn('socket.MaxFrictionTorque = 0', source)
        self.assertNotIn('joint.Enabled = false', source)

    def test_avatar_joint_upgrade_animation_constraints_are_released_for_physics(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('object:IsA("AnimationConstraint")', source)
        self.assertIn('object.IsKinematic = false', source)
        self.assertIn('object.MaxForce = 0', source)
        self.assertIn('object.MaxTorque = 0', source)
        self.assertIn('object:IsA("BallSocketConstraint")', source)

    def test_ragdoll_has_physical_input_drive_instead_of_dead_controls(self):
        server = (SERVER / "main.server.lua").read_text()
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('MadWheelRagdollInput', server)
        self.assertIn('VectorForce', server)
        self.assertIn('ApplyImpulse', server)
        self.assertIn('humanoid.MoveDirection', client)
        self.assertIn('FireServer', client)

    def test_humanoid_controller_cannot_hold_rig_upright(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('humanoid.EvaluateStateMachine = false', source)
        self.assertIn('humanoid.PlatformStand = true', source)
        self.assertIn('humanoid.AutoRotate = false', source)
        self.assertIn('humanoid:ChangeState(Enum.HumanoidStateType.Physics)', source)
        self.assertIn('animate:Destroy()', source)

    def test_limbs_are_physical_and_root_is_not_a_rigid_anchor(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('object.Anchored = false', source)
        self.assertIn('object.CanCollide = object ~= root', source)
        self.assertIn('object.Massless = object == root', source)
        self.assertIn('root:SetNetworkOwner(nil)', source)

    def test_r6_and_r15_joints_have_loose_limits(self):
        source = (SERVER / "RagdollController.lua").read_text()
        for name in ("Neck", "Waist", "RootJoint", "Shoulder", "Hip", "Elbow", "Knee"):
            self.assertIn(name, source)

    def test_client_camera_tracks_humanoid(self):
        source = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('camera.CameraSubject = humanoid', source)


if __name__ == "__main__":
    unittest.main()

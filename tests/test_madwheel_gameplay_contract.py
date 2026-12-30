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
        self.assertIn('socket.MaxFrictionTorque = 0', source)
        self.assertIn('motor:Destroy()', source)

    def test_avatar_joint_upgrade_animation_constraints_are_released_for_physics(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('object:IsA("AnimationConstraint")', source)
        self.assertIn('joint.IsKinematic = false', source)
        self.assertIn('joint.MaxForce = 0', source)
        self.assertIn('joint.MaxTorque = 0', source)
        self.assertIn('object:IsA("BallSocketConstraint")', source)

    def test_ragdoll_uses_live_player_module_controls_not_disabled_humanoid_movedirection(self):
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('UserInputService.TouchStarted:Connect(beginTouch)', client)
        self.assertIn('UserInputService.TouchMoved:Connect(updateTouch)', client)
        self.assertIn('UserInputService.TouchEnded:Connect(endTouch)', client)
        self.assertIn('inLeftControlArea', client)
        self.assertIn('TOUCH_RADIUS = 76', client)
        self.assertIn('touchGui.Enabled = false', client)
        self.assertIn('jumpGui.Name = "MadWheelTouchControls"', client)
        self.assertIn('jumpButton.Name = "JumpButton"', client)
        self.assertIn('jumpButton.Activated:Connect(requestJump)', client)
        self.assertIn('Workspace.CurrentCamera', client)
        self.assertIn('inputEvent:FireServer("move", getWorldMoveVector())', client)
        self.assertNotIn('humanoid.MoveDirection', client)
        self.assertNotIn('controls:GetMoveVector()', client)

    def test_ragdoll_has_server_physical_drive_and_jump(self):
        server = (SERVER / "main.server.lua").read_text()
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('MadWheelRagdollInput', server)
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('ActiveRagdollController.SetMoveDirection', server)
        self.assertIn('ActiveRagdollController.Jump', server)
        self.assertIn('VectorForce', active)
        self.assertIn('ApplyImpulse', active)
        self.assertIn('local WALK_SPEED = 10.0', active)
        self.assertIn('local DRIVE_RESPONSE = 12.0', active)
        self.assertIn('local MAX_DRIVE_FORCE = 2500', active)
        self.assertNotIn('MW_ActiveFootStepGuide', active)
        self.assertIn('FireServer("jump")', client)

    def test_ragdoll_jump_uses_foot_grounding_and_impulses_all_body_assemblies(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('footGrounded(state, state.leftFoot)', active)
        self.assertIn('footGrounded(state, state.rightFoot)', active)
        self.assertIn('local function isNearGround(part, distance)', active)
        self.assertIn('Vector3.new(0, -distance, 0)', active)
        self.assertNotIn('if not state then return false end', active.split('function ActiveRagdollController.Jump', 1)[1].split('local function destroyLegDrive', 1)[0])
        self.assertIn('for _, part in ipairs(character:GetDescendants()) do', active)
        self.assertIn('assembly:ApplyImpulse(Vector3.new(0, assembly.AssemblyMass * 42, 0))', active)
        self.assertIn('seenAssemblies[assembly] = true', active)

    def test_drive_and_jump_are_distributed_across_physical_assemblies(self):
        server = (SERVER / "main.server.lua").read_text()
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('state.pelvis', active)
        self.assertIn('driveForces = driveForces', active)
        self.assertIn('MW_ActiveBodyDrive', active)
        self.assertIn('driveItem.force.Force', active)
        self.assertIn('joint.Enabled = true', active)
        self.assertIn('ACTIVE_JOINT_NAMES', active)
        self.assertNotIn('"LeftShoulder"', active.split('local ACTIVE_JOINT_NAMES', 1)[1].split('\n', 1)[0])
        self.assertIn('totalMass', active)
        self.assertIn('addLegDrive(', active)
        self.assertIn('MW_ActiveLegDrive', active)
        self.assertIn('state.gaitPhase', active)
        self.assertIn('leftLeg.force.Force', active)
        self.assertIn('rightLeg.force.Force', active)
        self.assertNotIn('root:ApplyImpulse', active)
        self.assertNotIn('Attachment0 = root', active)

    def test_server_owns_the_aju_root_assembly(self):
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('root:SetNetworkOwner(nil)', ragdoll)

    def test_aju_ragdoll_preserves_the_builtin_socket_graph(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('local physicalSockets = {}', source)
        self.assertIn('if physicalJointCount == 0 then', source)
        self.assertIn('MadWheelPhysicalJointCount', source)
        aju = source.split('if #animationJoints > 0 then', 1)[1].split('else', 1)[0]
        self.assertNotIn('Instance.new("BallSocketConstraint")', aju)
        self.assertNotIn('socket.Enabled = true', aju)

    def test_aju_ragdoll_requires_builtin_physical_joints_before_releasing_animation(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('if physicalJointCount == 0 then', source)
        self.assertIn('return false', source)
        self.assertIn('joint.IsKinematic = false', source)

    def test_humanoid_controller_cannot_hold_rig_upright(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('humanoid.AutoRotate = false', source)
        self.assertIn('humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)', source)
        self.assertIn('humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)', source)
        self.assertIn('animate.Disabled = true', source)
        self.assertIn('track:Stop(0)', source)
        self.assertNotIn('animator:Destroy()', source)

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

    def test_arena_has_an_explicit_noncollidable_spawn_point(self):
        server = (SERVER / "main.server.lua").read_text()
        self.assertIn('Instance.new("SpawnLocation")', server)
        self.assertIn('spawnPoint.Name = "MadWheelSpawnPoint"', server)
        self.assertIn('spawnPoint.CanCollide = false', server)
        self.assertIn('spawnPoint.Enabled = false', server)
        self.assertIn('local SPAWN_HEIGHT = 4.0', server)
        self.assertIn('arenaFloor.CanTouch = false', server)

    def test_spawn_point_is_noncollidable_and_floor_is_the_only_ground_contact(self):
        server = (SERVER / "main.server.lua").read_text()
        self.assertIn('Instance.new("SpawnLocation")', server)
        self.assertIn('spawnPoint.Name = "MadWheelSpawnPoint"', server)
        self.assertIn('spawnPoint.CanCollide = false', server)
        self.assertIn('spawnPoint.Enabled = false', server)
        self.assertIn('local SPAWN_HEIGHT = 4.0', server)
        self.assertIn('arenaFloor.CanTouch = false', server)

    def test_spawn_requires_a_real_raycast_hit_on_the_arena_floor(self):
        server = (SERVER / "main.server.lua").read_text()
        self.assertIn('Workspace:Raycast(root.Position, Vector3.new(0, -32, 0), groundParams)', server)
        self.assertIn('groundHit.Instance ~= arenaCollisionFloor', server)

    def test_round_arena_uses_flat_collision_deck_and_radial_elimination(self):
        server = (SERVER / "main.server.lua").read_text()
        self.assertIn('arenaFloor.Shape = Enum.PartType.Cylinder', server)
        self.assertIn('arenaFloor.CanCollide = false', server)
        self.assertIn('arenaCollisionFloor.Size = Vector3.new(ARENA_RADIUS * 2, ARENA_THICKNESS, ARENA_RADIUS * 2)', server)
        self.assertIn('arenaCollisionFloor.Transparency = 1', server)
        self.assertIn('radialDistance >= ARENA_RADIUS - 1.5', server)
        self.assertIn('humanoid.Health = 0', server)

    def test_ragdoll_ready_flag_is_set_only_after_physics_activation(self):
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('MadWheelCollidableBodyPartCount', ragdoll)
        self.assertLess(
            ragdoll.index('humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)'),
            ragdoll.index('character:SetAttribute("MadWheelRagdoll", true)')
        )

    def test_ragdoll_activates_on_first_physics_frame_after_spawn(self):
        server = (SERVER / "main.server.lua").read_text()
        self.assertIn('RunService.Heartbeat:Wait()', server)
        self.assertNotIn('task.wait(0.35)', server)

    def test_arena_and_ragdoll_body_share_a_collidable_collision_group(self):
        server = (SERVER / "main.server.lua").read_text()
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('arenaCollisionFloor.CollisionGroup = "Default"', server)
        self.assertIn('object.CollisionGroup = "Default"', ragdoll)

    def test_aju_physical_sockets_are_enabled_before_force_free_animation_mode(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('joint.IsKinematic = false', source)
        self.assertIn('joint.MaxForce = 0', source)
        self.assertIn('joint.MaxTorque = 0', source)
        self.assertIn('joint.Enabled = false', source)
        self.assertNotIn('socket.Enabled = true', source)

    def test_mobile_jump_has_an_explicit_touch_action_when_humanoid_jump_is_disabled(self):
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('ContextActionService:BindAction("MadWheelJump"', client)
        self.assertIn('false, Enum.KeyCode.Space', client)
        self.assertIn('jumpButton.Text = "JUMP"', client)
        self.assertIn('inputEvent:FireServer("jump")', client)
        self.assertIn('humanoid.JumpPower = 0', ragdoll)
        self.assertNotIn('UserInputService.JumpRequest', client)

    def test_client_camera_tracks_physical_body_not_massless_root(self):
        source = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('camera.CameraSubject = bodySubject or humanoid', source)


    def test_aju_socket_matching_uses_body_part_pairs_not_attachment_identity(self):
        source = (SERVER / "RagdollController.lua").read_text()
        aju = source.split('if #animationJoints > 0 then', 1)[1].split('else', 1)[0]
        self.assertNotIn('jointPart0', aju)
        self.assertNotIn('jointPart1', aju)

    def test_aju_ragdoll_does_not_add_custom_foot_collision_parts(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertNotIn('MW_RagdollFootCollider', source)
        self.assertNotIn('function addFootContactCollider', source)
        self.assertNotIn('Instance.new("WeldConstraint")', source)

    def test_ball_socket_constraints_use_only_supported_properties(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertNotIn('RigidityEnabled', source)

    def test_aju_animation_constraints_are_disabled_after_physical_release(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('joint.IsKinematic = false', source)
        self.assertIn('joint.MaxForce = 0', source)
        self.assertIn('joint.MaxTorque = 0', source)
        self.assertIn('joint.Enabled = false', source)

    def test_ragdoll_uses_aju_state_without_platform_stand_or_state_machine_override(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertIn('humanoid:ChangeState(Enum.HumanoidStateType.Ragdoll)', source)
        self.assertIn('humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)', source)
        self.assertNotIn('humanoid.PlatformStand = true', source)
        self.assertIn('humanoid.EvaluateStateMachine = false', source)
        self.assertIn('humanoid.RequiresNeck = false', source)

    def test_spawn_enters_a_physical_tumble_instead_of_remaining_in_standing_pose(self):
        server = (SERVER / "main.server.lua").read_text()
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        self.assertIn("RagdollController.ApplySpawnCollapse(character, player.UserId)", server)
        self.assertIn("function RagdollController.ApplySpawnCollapse", ragdoll)
        self.assertIn("ApplyAngularImpulse", ragdoll)

    def test_players_spawn_as_generated_avatar_ragdoll_models_not_default_characters(self):
        server = (SERVER / "main.server.lua").read_text()
        project = (ROOT / "default.project.json").read_text()
        factory = (SERVER / "AvatarRagdollFactory.lua").read_text()
        self.assertIn("AvatarRagdollFactory.Create", server)
        self.assertIn("player.Character = character", server)
        self.assertNotIn("player:LoadCharacter()", server)
        self.assertIn("GetHumanoidDescriptionFromUserIdAsync", factory)
        self.assertIn("CreateHumanoidModelFromDescriptionAsync", factory)
        self.assertIn("Enum.HumanoidRigType.R15", factory)
        self.assertIn("MadWheelRagdollModel", factory)


    def test_on_foot_uses_a_separate_active_physics_controller(self):
        server = (SERVER / "main.server.lua").read_text()
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('require(script.Parent:WaitForChild("ActiveRagdollController"))', server)
        self.assertIn('ActiveRagdollController.Start(character)', server)
        self.assertIn('ActiveRagdollController.SetMoveDirection', server)
        self.assertIn('ActiveRagdollController.Jump', server)
        self.assertIn('MadWheelRagdollMode', active)
        self.assertIn('VectorForce', active)
        self.assertNotIn('Instance.new("Torque")', active)
        self.assertIn('ApplyImpulse', active)
        self.assertIn('MAX_DRIVE_FORCE', active)
        self.assertIn('function ActiveRagdollController.Stop', active)

    def test_active_ragdoll_releases_idle_leg_forces_and_preserves_aju_state(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("if state.leftLeg then state.leftLeg.force.Force = Vector3.zero end", active)
        self.assertIn("if state.rightLeg then state.rightLeg.force.Force = Vector3.zero end", active)
        self.assertNotIn("humanoid.PlatformStand = true", active)
        self.assertNotIn("humanoid.EvaluateStateMachine = false", active)

    def test_active_ragdoll_is_physical_and_does_not_restore_default_humanoid_animations(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('VectorForce', active)
        self.assertIn('VectorForce', active)
        self.assertIn('ApplyImpulse', active)
        self.assertIn('humanoid.PlatformStand', active) if 'humanoid.PlatformStand' in active else self.assertIn('MadWheelRagdollMode', active)
        self.assertNotIn('LoadAnimation', active)
        self.assertNotIn('Humanoid:Move', active)

    def test_on_foot_arms_remain_fully_passive_and_turning_has_inertia(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('MW_ActiveBodyDrive', active)
        self.assertIn('ACTIVE_JOINT_NAMES', active)
        self.assertIn('"LeftHip"', active)
        self.assertNotIn('"LeftShoulder"', active)
        self.assertIn('state.direction = flat.Magnitude > 1 and flat.Unit or flat', active)
        self.assertIn('local WALK_SPEED = 10.0', active)

    def test_vehicle_passive_mode_can_stop_active_balance_without_changing_ragdoll_joints(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('function ActiveRagdollController.Stop', active)
        self.assertIn('MadWheelRagdollMode', active)
        self.assertIn('for _, driveItem in ipairs(state.driveForces or {}) do', active)
        self.assertIn('driveItem.force:Destroy()', active)
        self.assertIn('driveItem.attachment:Destroy()', active)
        self.assertIn('joint.Enabled = false', active)
        self.assertNotIn('socket.UpperAngle = limits.upper', active)
        self.assertNotIn('state.righting', active)

    def test_active_ragdoll_avoids_joint_stretch_and_foot_platform_snagging(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        self.assertNotIn("MW_ActiveFootStepGuide", active)
        self.assertNotIn("MW_ActiveStandingHeight", active)
        self.assertNotIn("MW_ActiveImperfectBalance", active)
        self.assertIn("MW_ActiveLegDrive", active)
        self.assertIn("MAX_LEG_ACCELERATION", active)
        self.assertNotIn("MW_RagdollFootCollider", ragdoll)
        self.assertIn("local MAX_DRIVE_FORCE = 2500", active)
        self.assertIn("local WALK_SPEED = 10.0", active)

    def test_engine_physics_workflow_tracks_all_production_ragdoll_inputs(self):
        workflow = (ROOT / ".github/workflows/test-active-ragdoll.yml").read_text()
        for path in (
            "src/server/RagdollController.lua",
            "src/server/AvatarRagdollFactory.lua",
            "src/server/main.server.lua",
            "src/server/ActiveRagdollController.lua",
        ):
            self.assertIn(f"      - {path}", workflow)

    def test_automated_validation_workflows_never_publish(self):
        workflows = ROOT / ".github/workflows"
        for name in ("publish-private-test.yml", "test-active-ragdoll.yml"):
            source = (workflows / name).read_text()
            self.assertNotIn("versionType=Published", source, name)
            self.assertNotIn("Publish candidate", source, name)
            self.assertNotIn("Publish tested candidate", source, name)

    def test_active_gait_uses_one_joint_solver_and_keeps_head_passive(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("local JOINT_ANGULAR_STRENGTH = 8", active)
        self.assertIn("local JOINT_MAX_TORQUE = 550", active)
        self.assertIn("local BALANCE_STRENGTH = 5", active)
        self.assertIn('character:FindFirstChild(jointName .. "BallSocket", true)', active)
        self.assertIn("if socket then socket.Enabled = false end", active)
        self.assertIn("if socket and socket.Parent then socket.Enabled = true end", active)
        self.assertIn("local gaitCounterSway = math.sin(state.gaitPhase)", active)
        self.assertNotIn("MW_ActiveHeadDamping", active)

    def test_active_ragdoll_has_physical_upright_balance_and_cleans_it_up(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('Instance.new("AlignOrientation")', active)
        self.assertIn('MW_ActiveUprightBalance', active)
        self.assertIn('balance.CFrame', active)
        self.assertIn('balance.MaxTorque', active)
        self.assertIn('balance:Destroy()', active)

if __name__ == "__main__":
    unittest.main()

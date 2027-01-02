import json
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SERVER = ROOT / "src/server"
CLIENT = ROOT / "src/client"


class PhysicalRagdollTests(unittest.TestCase):
    def test_vehicle_touch_joystick_is_dynamic_and_has_no_visible_stick_art(self):
        client = (CLIENT / "VehicleControls.client.lua").read_text()
        self.assertIn("UserInputService.TouchStarted:Connect(beginTouch)", client)
        self.assertIn("UserInputService.TouchMoved:Connect(updateTouch)", client)
        self.assertIn("UserInputService.TouchEnded:Connect(endTouch)", client)
        self.assertIn("touchOrigin = Vector2.new(input.Position.X, input.Position.Y)", client)
        self.assertIn("local delta = position - touchOrigin", client)
        self.assertIn("MAX_RADIUS = 76", client)
        self.assertIn("GuiService.TouchControlsEnabled = not active", client)
        self.assertNotIn('base.Name = "MovementJoystick"', client)
        self.assertNotIn('knob.Name = "StickKnob"', client)
        self.assertNotIn('hint.Text = "DRIVE"', client)
        self.assertIn("invisible touch-zone origin", client)
        self.assertNotIn("virtual stick origin", client)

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

    def test_lawnmower_tune_limits_bounce_and_uncontrolled_acceleration(self):
        tune = (ROOT / "src/shared/RaycerConfigs/Lawnmower.lua").read_text()
        self.assertIn("MAX_SPEED = 36", tune)
        self.assertIn("ACCELERATION = 18", tune)
        self.assertIn("SUSPENSION_TRAVEL = 0.35", tune)
        self.assertIn("SUSPENSION_DAMPING = 1.2", tune)
        self.assertNotIn("SUSPENSION_TRAVEL = 2.2", tune)

    def test_on_foot_touch_zone_is_invisible_and_keeps_jump_as_the_only_movement_button(self):
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('movementTouchShield.Name = "MovementTouchShield"', client)
        self.assertIn('movementTouchShield.BackgroundTransparency = 1', client)
        self.assertIn('movementTouchShield.Text = ""', client)
        self.assertIn('movementTouchShield.Size = UDim2.new(0.55, 0, 1, 0)', client)
        self.assertIn('jumpButton.Name = "JumpButton"', client)
        self.assertNotIn('Visible left-side virtual joystick', client)
        self.assertNotIn('virtual joystick', client.lower())

    def test_ragdoll_uses_live_player_module_controls_not_disabled_humanoid_movedirection(self):
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('UserInputService.TouchStarted:Connect(beginTouch)', client)
        self.assertIn('UserInputService.TouchMoved:Connect(updateTouch)', client)
        self.assertIn('UserInputService.TouchEnded:Connect(endTouch)', client)
        self.assertIn('inLeftControlArea', client)
        self.assertIn('TOUCH_RADIUS = 76', client)
        self.assertIn('touchGui.Enabled = false', client)
        self.assertIn('jumpGui.Name = "MadWheelTouchControls"', client)
        self.assertIn('touchOrigin = touchPoint', client)
        self.assertIn('local delta = position - touchOrigin', client)
        self.assertIn('local TOUCH_RADIUS = 76', client)
        self.assertNotIn('MovementJoystick', client)
        self.assertNotIn('StickKnob', client)
        self.assertIn('jumpButton.Name = "JumpButton"', client)
        self.assertIn('jumpButton.Activated:Connect(requestJump)', client)
        self.assertIn('Workspace.CurrentCamera', client)
        self.assertIn('inputEvent:FireServer("move", getWorldMoveVector())', client)
        self.assertNotIn('humanoid.MoveDirection', client)
        self.assertNotIn('controls:GetMoveVector()', client)

    def test_active_ragdoll_uses_single_pelvis_controller(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("MW_HalfSwordPelvisController", active)
        self.assertIn("MW_PelvisSoftTether", active)
        self.assertIn("tether.RigidityEnabled = false", active)
        self.assertIn("MW_PelvisSoftOrientation", active)
        self.assertIn("orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment", active)
        self.assertIn("controller.orientation.CFrame = headingFrame", active)
        self.assertIn("MW_ControllerHeading", active)
        self.assertNotIn("MW_PelvisControllerDrive", active)
        self.assertNotIn("MW_ActiveBodyDrive", active)
        self.assertNotIn("MW_ActiveLegDrive", active)
    def test_ragdoll_jump_uses_foot_grounding_and_impulses_all_body_assemblies(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        jump = active.split("function ActiveRagdollController.Jump", 1)[1].split("function ActiveRagdollController.Stop", 1)[0]
        self.assertIn("isFootGrounded(character, foot.part)", jump)
        self.assertIn("controller:ApplyImpulse", jump)
        self.assertIn("if not grounded and now - (state.lastGroundedAt or 0) > 0.14 then return false end", jump)
        self.assertIn("foot.align.Enabled = false", jump)
        self.assertIn("foot.landingPending = false", jump)
    def test_active_locomotion_force_is_applied_through_physical_feet(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("FOOT_SERVO_FORCE", active)
        self.assertIn("foot.align.Position = foot.finish", active)
        self.assertIn("foot.planted = true", active)
        self.assertNotIn("controller.drive.Force", active)
        self.assertIn('STEP_IMPULSE_SPEED', active)
        self.assertIn('foot.part:ApplyImpulse(-state.direction.Unit * stepImpulse * 0.25', active)
        self.assertIn('pelvis:ApplyImpulse(state.direction.Unit * pelvis.AssemblyMass', active)
        self.assertIn('pelvis:ApplyImpulse(state.direction.Unit * pelvis.AssemblyMass', active)
        self.assertNotIn('MW_PelvisControllerDrive', active)
        self.assertNotIn("driveForces", active)
        self.assertIn("MW_SoftTorsoSway", active)
        self.assertIn("TORSO_MAX_SPRING_TORQUE = 180000", active)
        self.assertIn("TORSO_ACCEL_LEAN_SCALE = 0.012", active)
        self.assertIn("STEP_IMPULSE_SPEED = 7.2", active)
        self.assertIn("facing = initialFacing.Unit", active)
        self.assertIn("local facing = state.facing", active)
        self.assertIn("controller.heading.CFrame = headingFrame", active)
        self.assertIn("local desiredUp = (Vector3.yAxis + desiredLean).Unit", active)
        self.assertIn("local targetRight = facing:Cross(desiredUp).Unit", active)
        self.assertIn("local targetBack = targetRight:Cross(desiredUp).Unit", active)
        self.assertIn("CFrame.fromMatrix(", active)
        self.assertIn("upperTorso:ApplyAngularImpulse(", active)
        self.assertIn("tiltError * 65 - angularAlongAxis * 24, -28, 28", active)
        self.assertIn("local tiltAxis = desiredUp:Cross(currentUp)", active)
        self.assertIn("math.tan(math.rad(8))", active)
    def test_foot_plant_transfers_net_forward_impulse_to_the_pelvis_controller(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        landing = active.split("if foot.landingPending then", 1)[1].split("\n            end", 1)[0]
        self.assertIn("pelvis:ApplyImpulse(state.direction.Unit * pelvis.AssemblyMass", landing)
        self.assertIn("* STEP_IMPULSE_SPEED * speedScale * 1.0", landing)
        self.assertIn("root:ApplyImpulse(state.direction.Unit * root.AssemblyMass", landing)
        grounded = active.split("local function isFootGrounded", 1)[1].split("\nend", 1)[0]
        self.assertIn("foot.Position + Vector3.new(0, foot.Size.Y * 0.5 + 0.12, 0)", grounded)
        self.assertNotIn("foot.Position - Vector3.new(0, 0.1, 0)", grounded)
        self.assertIn("footState.part.Size.Y * 0.5 + 0.02", active)
        self.assertIn("foot.part.Size.Y * 0.5 + 0.02", active)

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
        self.assertIn('if not confirmedMountedSeat and not humanoid.SeatPart then', source)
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
        self.assertIn('not groundHit.Instance:IsDescendantOf(arena)', server)

    def test_round_arena_uses_one_continuous_bowl_surface_and_radial_elimination(self):
        server = (SERVER / "main.server.lua").read_text()
        self.assertIn('arenaFloor.Shape = Enum.PartType.Cylinder', server)
        self.assertIn('arenaFloor.CanCollide = false', server)
        self.assertIn('arenaCollisionFloor.Size = Vector3.new(ARENA_RADIUS * 2, ARENA_THICKNESS, ARENA_RADIUS * 2)', server)
        self.assertIn('arenaCollisionFloor.Transparency = 1', server)
        self.assertIn('arenaCollisionFloor.CanCollide = false', server)
        self.assertIn('ArenaBowl.Create(arena)', server)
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

    def test_on_foot_turning_and_gait_are_responsive_to_small_joystick_changes(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn("facing = initialFacing.Unit", active)
        self.assertIn("STEP_INTERVAL = 0.24", active)
        self.assertIn("STEP_DURATION = 0.30", active)
        self.assertIn("STEP_LIFT = 1.0", active)
        self.assertIn("STEP_IMPULSE_SPEED = 7.2", active)
        self.assertIn("local facing = state.facing", active)
        self.assertIn("local direction = Vector3.new(move.X, 0, move.Z)", client)
        self.assertNotIn("local direction = right * move.X - forward * move.Z", client)
        self.assertIn("SEND_INTERVAL = 0.033", client)
        self.assertIn("local INPUT_DEADZONE = 0.035", client)

    def test_jump_landing_replants_feet_and_neutral_input_brakes_sliding(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("local function recoverFootPlantAfterJump(state, now)", active)
        self.assertIn("state.jumpRecoveryPending", active)
        self.assertIn("foot.align.Enabled = true", active)
        self.assertIn("local NEUTRAL_BRAKE_RESPONSE = 8", active)
        self.assertIn("if state.inputMagnitude <= 0.035 then", active)
        self.assertIn("root.AssemblyLinearVelocity = Vector3.new(horizontalVelocity.X, velocity.Y, horizontalVelocity.Z)", active)
        self.assertIn("pelvisVelocity.X * brake", active)
        self.assertIn("JUMP_LANDING_HORIZONTAL_SPEED", active)

    def test_client_camera_tracks_physical_body_not_massless_root(self):
        source = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('camera.CameraSubject = humanoid', source)
        self.assertNotIn('camera.CameraSubject = controller', source)
        self.assertNotIn('FindFirstChild("MW_HalfSwordPelvisController")', source)


    def test_aju_socket_matching_uses_body_part_pairs_not_attachment_identity(self):
        source = (SERVER / "RagdollController.lua").read_text()
        aju = source.split('if #animationJoints > 0 then', 1)[1].split('else', 1)[0]
        self.assertNotIn('jointPart0', aju)
        self.assertNotIn('jointPart1', aju)

    def test_aju_ragdoll_does_not_add_custom_foot_collision_parts(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertNotIn('MW_RagdollFootCollider', source)
        self.assertNotIn('function addFootContactCollider', source)
        # Mounted lower-body welds plant the seated legs; they are not floor colliders.
        self.assertIn('weld.Name = "MW_MountedLowerBodyWeld"', source)

    def test_ball_socket_constraints_use_only_supported_properties(self):
        source = (SERVER / "RagdollController.lua").read_text()
        self.assertNotIn('socket.RigidityEnabled', source)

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
        self.assertIn("description.HeightScale = 1.05", factory)
        self.assertIn("description.BodyTypeScale = 1", factory)
        self.assertIn("description.ProportionScale = 1", factory)


    def test_avatar_uses_fixed_roblox_oliver_body_parts_and_preserves_user_cosmetics(self):
        factory = (SERVER / "AvatarRagdollFactory.lua").read_text()
        self.assertIn("description.Head = 12778883791", factory)
        self.assertIn("description.Torso = 3963871432", factory)
        self.assertIn("description.LeftArm = 3963861732", factory)
        self.assertIn("description.RightArm = 3963867514", factory)
        self.assertIn("description.LeftLeg = 3963864909", factory)
        self.assertIn("description.RightLeg = 3963869770", factory)
        self.assertIn("GetHumanoidDescriptionFromUserIdAsync(player.UserId)", factory)
        self.assertIn("description:GetAccessories(true)", factory)
        self.assertIn("description.Shirt", factory)
        self.assertIn("description.Pants", factory)
        self.assertIn("description.Face", factory)

    def test_torso_physical_sway_hard_limit_is_sixty_degrees(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("TORSO_HARD_LIMIT = math.rad(60)", active)
        self.assertIn("observedTilt > math.deg(TORSO_HARD_LIMIT)", active)

    def test_on_foot_uses_a_separate_active_physics_controller(self):
        server = (SERVER / "main.server.lua").read_text()
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('require(script.Parent:WaitForChild("ActiveRagdollController"))', server)
        self.assertIn('ActiveRagdollController.Start(character)', server)
        self.assertIn('ActiveRagdollController.SetMoveDirection', server)
        self.assertIn('ActiveRagdollController.Jump', server)
        self.assertIn('MadWheelRagdollMode', active)
        self.assertIn('MW_HalfSwordPelvisController', active)
        self.assertIn('ApplyImpulse', active)
        self.assertIn('function ActiveRagdollController.Stop', active)

    def test_active_pelvis_tracks_support_foot_and_smooths_between_feet(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("STEP_STANCE_WIDTH = 0.55", active)
        self.assertIn("HIP_STANCE_SPLAY = math.rad(3)", active)
        self.assertIn("local easedAlpha = alpha * alpha * (3 - 2 * alpha)", active)
        self.assertIn("local stanceSplay = leg.segment == \"Upper\" and sideSign * HIP_STANCE_SPLAY or 0", active)
        self.assertIn("TETHER_RESPONSIVENESS = 100", active)
        self.assertIn("TETHER_MAX_FORCE = 5000000", active)
        self.assertIn("tether.MaxVelocity = 80", active)
        self.assertIn("local function updatePelvisTetherTarget(state, deltaTime)", active)
        self.assertIn("local PELVIS_SUPPORT_FRACTION = 0.4", active)
        self.assertIn("local PELVIS_TARGET_HEIGHT_OFFSET = 0.25", active)
        self.assertIn("local supportPosition = supportSpan > 0.15", active)
        self.assertIn("rearPosition:Lerp(frontPosition, PELVIS_SUPPORT_FRACTION)", active)
        self.assertIn("leftPosition:Lerp(rightPosition, 0.5)", active)
        self.assertIn("state.controller.targetPart.Position = targetWorld", active)
        self.assertNotIn("PELVIS_TARGET_RESPONSE", active)
        self.assertIn("updatePelvisTetherTarget(state, deltaTime)", active)

    def test_active_ragdoll_preserves_passive_aju_limb_joints(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("MW_PelvisSoftTether", active)
        self.assertNotIn('Instance.new("AnimationConstraint")', active)
        self.assertNotIn('Instance.new("BallSocketConstraint")', active)
        self.assertNotIn("humanoid.PlatformStand = true", active)
    def test_active_ragdoll_is_physical_and_does_not_restore_default_humanoid_animations(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("AlignPosition", active)
        self.assertIn("ApplyImpulse", active)
        self.assertIn('"MW_" .. side .. "FootStepServo', active)
        self.assertNotIn("LoadAnimation", active)
        self.assertNotIn("Humanoid:Move", active)
    def test_on_foot_arms_remain_fully_passive_and_turning_has_inertia(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("MW_HalfSwordPelvisController", active)
        self.assertNotIn("LeftShoulder", active)
        self.assertNotIn("RightShoulder", active)
        self.assertIn("state.targetFacing = flat.Unit", active)
        self.assertIn("state.inputMagnitude = math.min(flat.Magnitude, 1)", active)
    def test_arms_are_not_velocity_clamped_and_air_flip_drives_full_body(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("PLANT_CONTACT_TIMEOUT = 0.06", active)
        self.assertNotIn("limb.AssemblyAngularVelocity = angularVelocity", active)
        self.assertNotIn("ARM_MAX_ANGULAR_SPEED", active)
        self.assertIn("segment:ApplyAngularImpulse(impulse * segment.AssemblyMass)", active)
        self.assertIn("JUMP_LAUNCH_FLIP_IMPULSE = 16.0", active)
        self.assertIn("AIR_CONTROL_TORQUE = 3.0", active)
        self.assertIn('"LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg"', active)
    def test_direction_reversal_preserves_momentum_and_uses_bounded_acceleration(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("INPUT_BRAKE_ACCELERATION = 10", active)
        self.assertIn("INPUT_ACCELERATION = 22", active)
        self.assertIn("INPUT_LATERAL_ACCELERATION = 12", active)
        self.assertIn("local reversing = horizontal.Magnitude > 1.0", active)
        self.assertIn("local driven = horizontal + velocityDelta", active)
        self.assertNotIn("local driven = horizontal:Lerp(targetVelocity, driveAlpha)", active)
        self.assertIn("INPUT_TURN_RESPONSIVENESS = 12.5", active)
    def test_vehicle_passive_mode_can_stop_active_balance_without_changing_ragdoll_joints(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("function ActiveRagdollController.Stop", active)
        self.assertIn("controller.capsule:Destroy()", active)
        self.assertNotIn("joint.Enabled = false", active)
    def test_active_ragdoll_avoids_joint_stretch_and_foot_platform_snagging(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        self.assertIn("MW_PelvisSoftTether", active)
        self.assertIn("TETHER_RESPONSIVENESS = 100", active)
        self.assertNotIn("MW_ActiveFootStepGuide", active)
        self.assertNotIn("MW_RagdollFootCollider", ragdoll)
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

    def test_active_controller_leaves_aju_ball_sockets_as_the_only_limb_solver(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertNotIn('Instance.new("AnimationConstraint")', active)
        self.assertNotIn('Instance.new("BallSocketConstraint")', active)
        self.assertIn("MW_SoftTorsoSway", active)
        self.assertIn('Instance.new("AlignOrientation")', active)
        self.assertIn("spring.Responsiveness = 18", active)
        self.assertIn("spring.MaxAngularVelocity = 12", active)
        self.assertIn("TORSO_MAX_SPRING_TORQUE = 180000", active)
        self.assertNotIn("MW_ActiveHeadDamping", active)
    def test_active_controller_has_soft_upright_capsule_and_cleans_it_up(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('Instance.new("AlignOrientation")', active)
        self.assertIn('MW_PelvisSoftOrientation', active)
        self.assertIn('orientation.MaxTorque', active)
        self.assertIn('controller.orientation:Destroy()', active)

    def test_active_controller_uses_ground_traced_alternating_physical_foot_steps(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('"MW_" .. side .. "FootStepServo"', active)
        self.assertIn('"MW_" .. side .. "FootStepAttachment"', active)
        self.assertIn('function beginFootStep', active)
        self.assertIn('function updateFootSteps', active)
        self.assertIn('local rayOrigin = foot.Position + Vector3.new(0, foot.Size.Y * 0.5 + 0.12, 0)', active)
        self.assertIn('local rayLength = foot.Size.Y + 0.6', active)
        self.assertIn('workspace:Raycast(point + Vector3.new(0, 3, 0)', active)
        self.assertIn('params.RespectCanCollide = true', active)
        self.assertIn('STEP_LIFT', active)
        self.assertIn('STEP_DURATION', active)
        self.assertIn('foot.start:Lerp(foot.finish, easedAlpha)', active)
        self.assertIn('foot.align.Enabled = true', active)
        self.assertIn('foot.planted = true', active)
    def test_active_locomotion_is_leg_driven_and_not_capsule_sliding(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('capsule.Shape = Enum.PartType.Block', active)
        self.assertIn('capsule.Size = Vector3.new(1.0, standingHeight * 2, 1.0)', active)
        self.assertIn('CFrame.lookAt(controllerPosition, controllerPosition + initialFacing.Unit, Vector3.yAxis)', active)
        self.assertIn('ground.Position + Vector3.new(0, standingHeight, 0)', active)
        self.assertIn('targetPart.Name = "MW_PelvisTarget"', active)
        self.assertIn('makeAttachment(targetPart, "MW_ControllerAttachment")', active)
        self.assertIn('makeAttachment(capsule, "MW_ControllerHeadingAttachment")', active)
        self.assertIn('state.controller.targetPart.Position = targetWorld', active)
        heading_update = active.split('controller.heading.CFrame = headingFrame', 1)[1]
        self.assertIn('updatePelvisTetherTarget(state, deltaTime)', heading_update)
        self.assertIn('local STANDING_HEIGHT_BIAS = 0.0', active)
        self.assertIn('standingHeight += STANDING_HEIGHT_BIAS', active)
        self.assertNotIn('capsule.CFrame = pelvis.CFrame * CFrame.Angles', active)
        self.assertIn('foot.align.Enabled = true', active)
        self.assertIn('foot.planted = true', active)
        self.assertIn('foot.align.Position = foot.finish', active)
        self.assertIn('STEP_LENGTH = 1.05', active)
        self.assertIn('STEP_LIFT = 1.0', active)
        self.assertIn('footState.part:ApplyImpulse', active)
        self.assertNotIn('controller.drive.Force = force', active)
        self.assertNotIn('local target = state.direction * WALK_SPEED', active)

    def test_active_legs_use_physical_hip_and_knee_pose_actuators(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("createLegPoseActuator", active)
        self.assertIn('MW_" .. side .. segment .. "Pose', active)
        self.assertIn('Enum.OrientationAlignmentMode.OneAttachment', active)
        self.assertIn('leg.align.CFrame = headingFrame * CFrame.Angles(', active)
        self.assertIn('KNEE_FLEX_ANGLE = math.rad(108)', active)
        self.assertIn('local kneeFlex = leg.segment == "Lower" and swing * KNEE_FLEX_ANGLE * travelSign or 0', active)
        self.assertIn('upperSwing + kneeFlex', active)
        self.assertIn('local upperSwing = -swing * math.rad(32) * travelSign', active)
        self.assertIn('STEP_IMPULSE_SPEED', active)
        self.assertIn('state.stepImpulseCount += 1', active)
        self.assertIn('createLegPoseActuator(character:FindFirstChild("LeftUpperLeg")', active)
        self.assertIn('createLegPoseActuator(character:FindFirstChild("RightLowerLeg")', active)

    def test_active_foot_controller_keeps_stance_foot_planted_between_steps(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('foot.planted = true', active)
        self.assertIn('foot.align.Enabled = true', active)
        self.assertIn('foot.align.Position = foot.finish', active)
        self.assertIn('foot.landingPending = true', active)
        self.assertIn('elseif foot.initialPlanting and not state.fracturedBones[foot.part.Name] then', active)
        self.assertIn('local closeToLanding = foot.finish', active)
        self.assertIn('PLANT_CONTACT_TIMEOUT', active)
        self.assertIn('foot.planted = true', active)
        self.assertIn('foot.initialPlanting = true', active)

    def test_active_gait_preserves_facing_for_backward_steps_and_keeps_torso_upright(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('facing = initialFacing.Unit', active)
        self.assertIn('local facing = state.facing', active)
        self.assertIn('state.direction:Dot(facing) >= 0 and 1 or -1', active)
        self.assertNotIn('leanPitch = math.clamp', active)
        self.assertIn('MW_SoftTorsoSway', active)
        self.assertIn('local accelerationLean = now >= state.leanStartTime', active)
        self.assertIn('-horizontalAcceleration * TORSO_ACCEL_LEAN_SCALE or Vector3.zero', active)
        self.assertIn('leanStartTime = os.clock() + 0.75', active)
        self.assertIn('state.torsoStabilizer.spring.CFrame = targetFrame.Rotation', active)
        self.assertIn("observedTilt > math.deg(TORSO_HARD_LIMIT)", active)
        self.assertIn("spring.RigidityEnabled = true", active)
        self.assertIn("observedTilt < 34", active)
        self.assertIn("state.maxTorsoSwayDegrees = 0", active)
        self.assertIn("torsoStabilizer.spring.RigidityEnabled = true", active)
        self.assertIn("torsoStabilizer.spring.CFrame = initialHeadingFrame.Rotation", active)
        self.assertIn("state.direction.Magnitude <= 0.035 and flat.Magnitude > 0.035", active)
        self.assertNotIn('MW_SoftHeadDamping', active)
        self.assertIn('TORSO_MAX_SPRING_TORQUE = 180000', active)
        self.assertIn('TORSO_MAX_SPRING_TORQUE = 180000', active)
        self.assertIn('Instance.new("AlignOrientation")', active)
        self.assertIn('state.torsoStabilizer.spring.CFrame = targetFrame.Rotation', active)
        self.assertIn('local accelerationLean = now >= state.leanStartTime', active)
        self.assertIn('-horizontalAcceleration * TORSO_ACCEL_LEAN_SCALE or Vector3.zero', active)
        self.assertIn('local movementLean = state.direction.Magnitude > 0.035', active)
        self.assertIn('local desiredLean = accelerationLean + neutralLean + movementLean', active)
        self.assertIn('local desiredUp = (Vector3.yAxis + desiredLean).Unit', active)
        self.assertIn('STEP_LENGTH = 1.05', active)
        self.assertIn('STEP_LIFT = 1.0', active)

    def test_head_spin_is_damped_without_orientation_lock_and_gait_uses_ground_reaction(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("head.AssemblyAngularVelocity *= math.exp(-10.0 * math.min(deltaTime, 0.05))", active)
        self.assertIn("MW_HeadCameraLook", active)
        self.assertIn("function ActiveRagdollController.SetLookDirection", active)
        self.assertIn('action == "look"', (SERVER / "main.server.lua").read_text())
        self.assertNotIn('createSoftBodyStabilizer(\n        head', active)
        self.assertIn('foot.part:ApplyImpulse(-state.direction.Unit * stepImpulse * 0.25)', active)
        self.assertIn('pelvis:ApplyImpulse(state.direction.Unit * pelvis.AssemblyMass', active)
        self.assertNotIn('root:ApplyImpulse(state.direction.Unit * state.totalMass', active)

    def test_jump_uses_coyote_grounding_and_rejected_taps_do_not_consume_cooldown(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        server = (SERVER / "main.server.lua").read_text()
        self.assertIn("lastGroundedAt = os.clock()", active)
        self.assertIn("now - (state.lastGroundedAt or 0) > 0.14", active)
        self.assertIn("isGrounded(character, state.controller.capsule)", active)
        self.assertIn("controller:ApplyImpulse(Vector3.new(0, controller.AssemblyMass * 54, 0))", active)
        self.assertIn("if now - (jumpTimes[player] or 0) < 0.18 then return end", server)
        self.assertIn("if ActiveRagdollController.Jump(character) then", server)
        self.assertNotIn("jumpTimes[player] = now\n        ActiveRagdollController.Jump(character)", server)

    def test_manual_avatar_assignment_explicitly_runs_idempotent_spawn_pipeline(self):
        server = (SERVER / "main.server.lua").read_text()
        assignment = server.index("player.Character = character")
        explicit_spawn = server.index("task.spawn(spawnRagdoll, player, character)", assignment)
        self.assertGreater(explicit_spawn, assignment)
        self.assertIn('if character:GetAttribute("MadWheelSpawnStarted") then return end', server)
        self.assertIn('character:SetAttribute("MadWheelSpawnStarted", true)', server)
        self.assertIn('character:SetAttribute("MadWheelSpawnReady", true)', server)

    def test_weapons_have_physical_mass_and_do_not_rigidly_lock_both_hands(self):
        combat = (SERVER / "CombatController.lua").read_text()
        self.assertIn("weapon.Massless = false", combat)
        self.assertIn("weapon.CustomPhysicalProperties = PhysicalProperties.new", combat)
        self.assertIn("WEAPON_MASS_DENSITY", combat)
        self.assertIn('DualSwords = 1.8', combat)
        self.assertIn('DualAxes = 5.0', combat)
        self.assertIn('Staff = 3.8', combat)
        self.assertNotIn("leftWeld.Part0 = left", combat)
        self.assertNotIn("leftWeld.Part1 = staff", combat)


    def test_raycer_directory_keeps_init_module_as_folder_child(self):
        raycer_module = (ROOT / "src" / "shared" / "Raycer" / "initModule.lua").read_text()
        vehicle_factory = (SERVER / "VehicleFactory.lua").read_text()
        client_bootstrap = (CLIENT / "RaycerBootstrap.client.lua").read_text()
        self.assertIn('const defaultConfigModule = script.Parent:WaitForChild("DefaultConfig")', raycer_module)
        self.assertIn('module == defaultConfigModule', raycer_module)
        self.assertIn('WaitForChild("Raycer")', vehicle_factory)
        self.assertIn('require(raycerFolder:WaitForChild("initModule"))', vehicle_factory)
        self.assertIn('WaitForChild("Raycer")', client_bootstrap)
        self.assertIn('require(raycerFolder:WaitForChild("initModule"))', client_bootstrap)
        self.assertTrue((ROOT / "src" / "shared" / "Raycer" / "DefaultConfig.lua").exists())
        self.assertFalse((ROOT / "src" / "shared" / "Raycer" / "init.lua").exists(),
                         "init.lua would turn the Raycer directory into a ModuleScript")

    def test_rojo_place_includes_lobby_loadout_combat_and_shared_scripts(self):
        project = (ROOT / "default.project.json").read_text()
        self.assertIn('"$path": "src/client"', project)
        self.assertIn('"$path": "src/server"', project)
        self.assertIn('"$path": "src/shared"', project)

    def test_lobby_state_is_initialized_and_play_equips_selected_weapon(self):
        server = (SERVER / "main.server.lua").read_text()
        self.assertIn('ensureInstance("RemoteEvent", "RequestPlay")', server)
        self.assertIn('ensureInstance("BindableEvent", "OpenMadWheelPage")', server)
        self.assertIn('LoadoutController.Init()', server)
        self.assertIn('player:SetAttribute("InLobby", true)', server)
        self.assertIn('requestPlay.OnServerEvent:Connect', server)
        self.assertIn('CombatController.Equip(player, character, player:GetAttribute("SelectedWeapon") or "DualSwords")', server)

    def test_lasso_loadout_has_a_visible_physical_loop_in_the_driver_hand(self):
        combat = (SERVER / "CombatController.lua").read_text()
        self.assertIn('elseif weaponName == "Lasso" then', combat)
        self.assertIn('"LassoLoopSegment"', combat)
        self.assertIn("bindWeaponHit", combat)
        self.assertIn("CombatController.TryLasso", combat)

    def test_lasso_touch_button_has_a_bound_server_remote(self):
        server = (SERVER / "main.server.lua").read_text()
        combat = (SERVER / "CombatController.lua").read_text()
        client = (CLIENT / "CombatControls.client.lua").read_text()
        self.assertIn("CombatController.BindLassoEvent(activeVehicles)", server)
        self.assertIn('event.Name = "UseLasso"', combat)
        self.assertIn("CombatController.TryLasso(player, vehicles)", combat)
        self.assertIn('ReplicatedStorage:WaitForChild("UseLasso")', client)
        self.assertIn("lassoEvent:FireServer()", client)

    def test_melee_weapons_physically_collide_with_all_bodies_without_self_damage(self):
        combat = (SERVER / "CombatController.lua").read_text()
        self.assertIn("weapon.CanCollide = true", combat)
        self.assertIn("weapon.CanTouch = true", combat)
        self.assertIn("target == ownerCharacter", combat)
        self.assertIn("DamageController.DamageHumanoid(targetHumanoid, damage)", combat)
        self.assertIn("DamageController.DamageVehicle(target, damage)", combat)
        self.assertNotIn("weapon.CanCollide = false", combat)


    def test_active_ragdoll_camera_keeps_humanoid_as_stable_subject(self):
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn("camera.CameraSubject = humanoid", client)
        self.assertNotIn("camera.CameraSubject = controller", client)
        self.assertNotIn('FindFirstChild("MW_HalfSwordPelvisController")', client)

    def test_jump_recovery_finishes_on_ground_and_clears_uncommanded_drift(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("JUMP_RECOVERY_TIMEOUT", active)
        self.assertIn("state.jumpRecoveryStartedAt", active)
        self.assertIn("recoverFootPlantAfterJump(state, now)", active)
        self.assertIn("if state.inputMagnitude <= 0.035 then", active)
        self.assertIn("JUMP_LANDING_HORIZONTAL_SPEED", active)

    def test_pelvis_balance_target_tracks_support_foot_and_smooths_between_feet(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("PELVIS_SUPPORT_FRACTION", active)
        self.assertIn("rearPosition:Lerp(frontPosition, PELVIS_SUPPORT_FRACTION)", active)
        self.assertIn("leftPosition:Lerp(rightPosition, 0.5)", active)
        self.assertIn("state.pelvisTargetPosition = targetWorld", active)
        self.assertIn("state.controller.targetPart.Position = targetWorld", active)
        self.assertNotIn("PELVIS_TARGET_RESPONSE", active)


    def test_death_screen_has_two_actions_and_ten_second_respawn_fallback(self):
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('deathGui.Name = "MadWheelDeathScreen"', client)
        self.assertIn('makeDeathButton(\n    "RespawnButton", "RESPAWN"', client)
        self.assertIn('makeDeathButton(\n    "LobbyButton", "LOBBY"', client)
        self.assertIn('DEATH_COUNTDOWN_SECONDS = 10', client)
        self.assertIn('deathActionEvent:FireServer(action)', client)
        self.assertIn('chooseDeathAction("respawn")', client)
        self.assertIn('chooseDeathAction("lobby")', client)
        self.assertIn('chooseDeathAction("respawn")', client.split('if remaining == 0', 1)[1])

    def test_server_death_actions_replace_dead_avatar_and_choose_lobby_or_arena(self):
        server = (SERVER / "main.server.lua").read_text()
        self.assertIn('ensureInstance("RemoteEvent", "MadWheelDeathAction")', server)
        self.assertIn('deathActionEvent.OnServerEvent:Connect', server)
        self.assertIn('player:SetAttribute("InLobby", action == "lobby")', server)
        self.assertIn('task.spawn(loadAvatarRagdollCharacter, player)', server)
        self.assertIn('player.Character = nil', server)
        self.assertIn('if player.Parent == Players and not player.Character then', server)
        self.assertNotIn('task.delay(RESPAWN_DELAY', server)

    def test_jump_is_locked_until_landing_and_allows_aerial_rotation(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        jump = active.split("function ActiveRagdollController.Jump", 1)[1].split("function ActiveRagdollController.Stop", 1)[0]
        self.assertIn('state.jumpInProgress', jump)
        self.assertIn('state.jumpInProgress = false', active)
        self.assertIn('ApplyAngularImpulse', jump)
        self.assertIn('state.jumpInProgress = true', jump)
        self.assertIn('local expectedFeet = 0', active)
        self.assertIn('recovered >= expectedFeet', active)

    def test_debug_full_floppy_toggle_and_per_bone_fracture_are_present(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('function ActiveRagdollController.SetFullFloppy', active)
        self.assertIn('function ActiveRagdollController.FractureBone', active)
        self.assertIn('local FRACTURABLE_BONES = {', active)
        self.assertIn('LeftUpperArm = true, LeftLowerArm = true', active)
        self.assertIn('LeftUpperLeg = true, LeftLowerLeg = true', active)
        self.assertIn('not FRACTURABLE_BONES[boneName]', active)
        damage = (SERVER / "DamageController.lua").read_text()
        combat = (SERVER / "CombatController.lua").read_text()
        self.assertIn('LeftHand = "LeftLowerArm"', damage)
        self.assertIn('LeftFoot = "LeftLowerLeg"', damage)
        self.assertIn('otherPart.Name == "Head" and 42 or 20', combat)
        self.assertIn('not state.fracturedBones[foot.part.Name]', active)
        self.assertIn('DEBUG: FULL BODY FLOPPY', client)
        self.assertIn('SkullFractured', active)
        raycer = (ROOT / "src/shared/Raycer/initModule.lua").read_text()
        self.assertIn('up.Y < 0.2 and (groundedCount >= 1 or chassisSupported)', raycer)
        self.assertIn('ground.Position + normal * 3', raycer)
        for tune in ("Wheelchair.lua", "Dumpster.lua", "Lawnmower.lua",
                     "GamingChair.lua", "SittingCloset.lua", "ShoppingCart.lua"):
            source = (ROOT / "src/shared/RaycerConfigs" / tune).read_text()
            self.assertRegex(source, r"FLIP_DELAY = [0-4](?:\\.[0-9]+)?")
        self.assertIn('Skull-only camera response', client)

    def test_on_foot_input_drives_controller_immediately_and_airborne_jump_keeps_flip_window(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("INPUT_DRIVE_RESPONSE", active)
        self.assertIn("INPUT_WALK_SPEED", active)
        self.assertIn("local targetVelocity = state.direction * INPUT_WALK_SPEED", active)
        self.assertIn("state.jumpHasLeftGround", active)
        self.assertIn("state.jumpStartY", active)
        self.assertIn("if not state.jumpRecoveryPending or not state.jumpHasLeftGround then return end", active)
        self.assertIn("JUMP_LAUNCH_FLIP_IMPULSE", active)
        self.assertIn("AIR_CONTROL_TORQUE", active)

    def test_pelvis_target_tracks_two_fifths_of_live_foot_support_without_smoothing_lag(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("local PELVIS_SUPPORT_FRACTION = 0.4", active)
        self.assertIn("local supportPosition = supportSpan > 0.15", active)
        self.assertIn("rearPosition:Lerp(frontPosition, PELVIS_SUPPORT_FRACTION)", active)
        self.assertIn("leftPosition:Lerp(rightPosition, 0.5)", active)
        self.assertIn("state.controller.targetPart.Position = targetWorld", active)
        self.assertNotIn("PELVIS_TARGET_RESPONSE", active)


    def test_active_ragdoll_ground_probes_include_bowl_ramps_and_centre_deck(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn('local bowl = arena and arena:FindFirstChild("BowlSurface")', active)
        self.assertIn('table.insert(groundTargets, bowl)', active)
        self.assertIn('params.FilterDescendantsInstances = groundTargets', active)

    def test_vehicle_rollover_recovery_accepts_chassis_ground_contact_when_wheels_are_airborne(self):
        raycer = (ROOT / "src/shared/Raycer/initModule.lua").read_text()
        self.assertIn('workspace:Raycast(seat.Position, -Vector3.yAxis * 4.5, rayParams)', raycer)
        self.assertIn('(groundedCount >= 1 or chassisSupported)', raycer)
        self.assertNotIn('groundedCount >= 2 then vehicle.flipTime', raycer)


if __name__ == "__main__":
    unittest.main()
    def test_active_gait_recovers_stalled_foot_plants_and_jump_recovery_constants_are_in_scope(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        recovery_fn = active.index("local function recoverFootPlantAfterJump")
        timeout_decl = active.index("local JUMP_RECOVERY_TIMEOUT =")
        self.assertLess(timeout_decl, recovery_fn, "Jump recovery timeout must be declared before the function that reads it")
        self.assertIn("PLANT_CONTACT_TIMEOUT", active)
        self.assertIn("foot.plantStarted", active)
        self.assertIn("foot.landingPending = false", active)
        self.assertIn("state.nextStep = now + 0.08", active)

    def test_passive_arms_have_bounded_spin_without_becoming_pose_locked(self):
        active = (SERVER / "ActiveRagdollController.lua").read_text()
        self.assertIn("ARM_ANGULAR_DAMPING", active)
        self.assertIn("ARM_MAX_ANGULAR_SPEED", active)
        self.assertIn("limb.AssemblyAngularVelocity = angularVelocity.Unit * ARM_MAX_ANGULAR_SPEED", active)
        self.assertNotIn("LeftUpperArmPose", active)


    def test_vehicle_touch_controls_only_disable_on_foot_touch_controls_when_seated(self):
        client = (CLIENT / "VehicleControls.client.lua").read_text()
        driving = client.split("local function isDriving()", 1)[1].split("\nend", 1)[0]
        self.assertIn('humanoid and humanoid.SeatPart', driving)
        self.assertIn('seat:IsA("VehicleSeat")', driving)
        self.assertIn('seat.Name == "DriveSeat"', driving)
        self.assertIn('seat.Occupant == humanoid', driving)
        self.assertIn("GuiService.TouchControlsEnabled = not active", client)

    def test_raycer_consumes_mobile_touch_axes_only_for_the_local_driver(self):
        raycer = (ROOT / "src/shared/Raycer/initModule.lua").read_text()
        self.assertIn('player:GetAttribute("MadWheelTouchY")', raycer)
        self.assertIn('player:GetAttribute("MadWheelTouchX")', raycer)
        self.assertIn('vehicle.seat.Occupant == humanoid', raycer)
        self.assertIn("vehicle.seat.ThrottleFloat = driverThrottle", raycer)
        self.assertIn("vehicle.seat.SteerFloat = driverSteer", raycer)


class ArenaBotTests(unittest.TestCase):
    def test_six_vehicle_bots_are_initialized_with_the_arena(self):
        main = (SERVER / "main.server.lua").read_text()
        self.assertIn('local BotController = require(script.Parent:WaitForChild("BotController"))', main)
        self.assertIn("BotController.Init(arena)", main)

    def test_bot_controller_spawns_one_bot_for_every_vehicle_and_drives_them(self):
        source = (SERVER / "BotController.lua").read_text()
        self.assertIn("VehicleDefinitions.Names", source)
        self.assertIn("BOT_COUNT = 6", source)
        self.assertIn("VehicleFactory.create", source)
        self.assertIn("RagdollController.EnableRagdoll", source)
        self.assertIn("DamageController.BindCharacter", source)
        self.assertIn("DamageController.BindVehicle", source)
        self.assertIn("ApplyImpulse", source)
        self.assertIn("ApplyAngularImpulse", source)
        self.assertIn("ArenaBowl.SurfaceNormalAt", source)
        self.assertIn('character:SetAttribute("IsMadWheelBot", true)', source)
        self.assertIn('vehicle:SetAttribute("IsMadWheelBot", true)', source)
        self.assertIn('seat:Sit(humanoid)', source)
        self.assertIn('character:SetAttribute("DriverUserId", -9000 - index)', source)
        self.assertIn("record.orbitDirection", source)
        self.assertIn("chassis:ApplyImpulse(radial.Unit * radialError * 0.7 * mass * deltaTime)", source)
        self.assertNotIn("inward.Unit * radialError", source)
        self.assertIn("radius >= 98.5 or position.Y < -8", source)
        fall_out = source.split("local function driveBot", 1)[1].split("local angle =", 1)[0]
        self.assertIn("record.humanoid.Health = 0", fall_out)
        self.assertNotRegex(fall_out, r"(?<![.\\w])humanoid\\.Health = 0")
    def test_mounted_driver_torso_is_secured_to_vehicle_after_ragdoll_activation(self):
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        server = (SERVER / "main.server.lua").read_text()
        bots = (SERVER / "BotController.lua").read_text()
        self.assertIn("function RagdollController.SecureMountedDriver", ragdoll)
        self.assertIn('align.Name = "MW_MountedTorsoAnchor"', ragdoll)
        self.assertIn("align.RigidityEnabled = true", ragdoll)
        self.assertIn("align.ApplyAtCenterOfMass = true", ragdoll)
        self.assertNotIn('MW_MountedTorsoOrientation', ragdoll)
        self.assertIn("RagdollController.SecureMountedDriver(character, driveSeat)", server)
        self.assertIn("RagdollController.SecureMountedDriver(character, seat)", bots)

    def test_mounted_lower_body_is_planted_as_one_vehicle_passenger(self):
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        secure = ragdoll.split("function RagdollController.SecureMountedDriver", 1)[1].split(
            "function RagdollController.ReleaseMountedDriver", 1
        )[0]
        self.assertIn('object.Enabled = false', secure)
        self.assertIn('object:SetAttribute("MW_MountedDisabled", true)', secure)
        self.assertIn('object:GetAttribute("MW_MountedDisabled") == true', ragdoll)
        self.assertIn('weld.Name = "MW_MountedLowerBodyWeld"', secure)
        self.assertIn('orientation.Name = "MW_MountedLowerBodyOrientation"', secure)
        self.assertIn('object.Name == "MW_MountedLowerBodyOrientation"', ragdoll)
        self.assertIn('object.Name == "MW_MountedLowerBodyWeld"', ragdoll)
        self.assertIn('character:SetAttribute("MadWheelMountedLowerBodyPlanted", true)', secure)
        self.assertIn('character:SetAttribute("MadWheelMountedLowerBodyPlanted", false)', ragdoll)
        self.assertIn('character:GetAttribute("MadWheelRagdollMode") ~= "active"',
                      (SERVER / "main.server.lua").read_text())
        client = (CLIENT / "RagdollClient.client.lua").read_text()
        self.assertIn('local onFoot = character ~= nil', client)
        self.assertIn('jumpButton.Visible = onFoot', client)
        self.assertIn('movementTouchShield.Visible = onFoot', client)

    def test_raycer_physics_wheels_are_hidden_behind_single_visible_wheel_detail_set(self):
        factory = (SERVER / "VehicleFactory.lua").read_text()
        self.assertIn("wheel.Transparency = 1", factory)
        self.assertIn("wheel.Name = corner.name", factory)
        self.assertIn('weld.Name = "MW_SpinningWheelVisual"', factory)
    def test_bowl_surface_has_dense_radial_geometry_and_owns_ground_collision(self):
        bowl = (SERVER / "ArenaBowl.lua").read_text()
        self.assertIn("local SEGMENTS = 48", bowl)
        self.assertIn("local RINGS = 10", bowl)
        self.assertIn("wedge.CanCollide = true", bowl)
        self.assertIn("wedge.Size = Vector3.new(arcWidth, rise, radialDepth + 0.12)", bowl)
        self.assertIn("local position = Vector3.new(midpoint.X, (y0 + y1) * 0.5, midpoint.Z)", bowl)
        self.assertNotIn("SURFACE_THICKNESS", bowl)
        self.assertIn('wedge.CollisionGroup = "Default"', bowl)
        self.assertIn("centre.CanCollide = true", bowl)
    def test_destroyed_vehicle_releases_player_and_npc_driver_as_surviving_active_ragdoll(self):
        damage = (SERVER / "DamageController.lua").read_text()
        ragdoll = (SERVER / "RagdollController.lua").read_text()
        server = (SERVER / "main.server.lua").read_text()
        bots = (SERVER / "BotController.lua").read_text()
        self.assertIn('vehicle:FindFirstChild("DriverCharacter")', damage)
        self.assertIn("RagdollController.ReleaseMountedDriver(character)", damage)
        self.assertIn('character:SetAttribute("MadWheelRagdollMode", "active")', damage)
        self.assertIn("function RagdollController.ReleaseMountedDriver(character)", ragdoll)
        self.assertIn('driverCharacter.Name = "DriverCharacter"', server)
        self.assertIn('driverCharacter.Name = "DriverCharacter"', bots)
        self.assertNotIn("vehicle.Destroying:Connect(function()\n            if humanoid.Parent and humanoid.Health > 0 then humanoid.Health = 0 end", bots)
    def test_active_ragdoll_camera_tracks_body_without_following_tumble_rotation(self):
        client = (ROOT / "src/client/RagdollClient.client.lua").read_text()
        self.assertIn("function createUprightCameraAnchor(character, humanoid)", client)
        self.assertIn("anchor.CFrame = CFrame.new(focus.Position)", client)
        self.assertIn('elseif mode == "active" then', client)
        self.assertIn("camera.CameraSubject = createUprightCameraAnchor(character, humanoid)", client)
    def test_lawnmower_deck_visual_stays_above_bowl_surface(self):
        factory = (SERVER / "VehicleFactory.lua").read_text()
        probe = (ROOT / "tests/luau/rustudio_live_gameplay_probe.server.lua").read_text()
        self.assertIn("Vector3.new(0, 0.9, -0.15)", factory)
        self.assertIn("deckClearance >= -0.05", probe)

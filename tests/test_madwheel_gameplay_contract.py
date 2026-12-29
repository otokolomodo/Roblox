import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SERVER = ROOT / "src/server"
CLIENT = ROOT / "src/client"


def read_source(path):
    if not path.exists():
        raise AssertionError(f"Expected gameplay implementation file is missing: {path.relative_to(ROOT)}")
    return path.read_text()


class CreatorStoreVehicleAssetTests(unittest.TestCase):
    def test_creator_store_models_are_loaded_as_sanitized_visual_shells(self):
        factory = read_source(SERVER / "VehicleFactory.lua")
        for asset_id in ("136484762793914", "5018305314", "404730882", "9435226454", "961375507", "14425133205"):
            with self.subTest(asset_id=asset_id):
                self.assertIn(asset_id, factory)
        self.assertIn("AssetService:LoadAssetAsync(assetId)", factory)
        self.assertIn("InsertService:LoadAsset(assetId)", factory)
        self.assertNotIn("if AssetService.AllowInsertFreeAssets then", factory)
        self.assertIn("item:IsA(\"LuaSourceContainer\")", factory)
        self.assertIn("item:IsA(\"Sound\")", factory)
        self.assertIn("attachCreatorStoreVisual(model, chassis, config)", factory)
        self.assertIn("visual:ScaleTo", factory)
        self.assertIn("weldParts(chassis, item)", factory)
        self.assertIn("using visible procedural fallback", factory)
        self.assertIn("PortaPottyCabin", factory)
        self.assertIn("ToiletSeat", factory)
        self.assertIn("PushMowerDeck", factory)
        self.assertIn("PushHandleGrip", factory)


class VehicleRosterTests(unittest.TestCase):
    def test_all_six_vehicle_definitions_share_the_common_physics_contract(self):
        source = read_source(SERVER / "VehicleDefinitions.lua")
        for vehicle in ("Wheelchair", "TrashCan", "Lawnmower", "GamingChair", "SittingCloset", "ShoppingCart"):
            with self.subTest(vehicle=vehicle):
                self.assertIn(vehicle, source)
        for field in ("Mass", "Acceleration", "MaxSpeed", "TurnAcceleration", "Traction", "Durability", "Skill"):
            with self.subTest(field=field):
                self.assertIn(field, source)

    def test_vehicle_skills_and_cooldowns_match_the_design(self):
        source = read_source(SERVER / "VehicleDefinitions.lua")
        for skill in ("WheelieGuard", "Jump", "Turbo", "WaterSpill", "Drift"):
            with self.subTest(skill=skill):
                self.assertIn(skill, source)
        self.assertIn("Cooldown = 8", source)
        self.assertIn("ActiveDuration = 6", source)
        self.assertEqual(source.count("BrakingAcceleration ="), 6)
        self.assertEqual(source.count("SeatOffsetY ="), 6)


class IndependentDamageTests(unittest.TestCase):
    def test_vehicle_durability_and_driver_health_are_separate(self):
        source = read_source(SERVER / "DamageController.lua")
        self.assertIn('vehicle:GetAttribute("Durability")', source)
        self.assertIn("humanoid:TakeDamage", source)
        self.assertIn("VehicleFactory.destroy", source)
        factory = read_source(SERVER / "VehicleFactory.lua")
        self.assertIn("DriverUserId", factory)
        self.assertIn("VehicleDurabilityMax", factory)
        self.assertIn("physicalDensity = math.clamp(config.Mass / chassisVolume", factory)

    def test_impact_damage_is_velocity_based_and_rate_limited(self):
        source = read_source(SERVER / "DamageController.lua")
        self.assertIn("AssemblyLinearVelocity", source)
        self.assertIn("ImpactThreshold", source)
        self.assertIn("lastHitAt", source)
        self.assertIn("DriverHP", source)
        self.assertIn("VehicleDurability", source)
        self.assertIn('otherModel:GetAttribute("DriverUserId") == driver.UserId', source)
        self.assertIn("for _, part in ipairs(vehicle:GetDescendants())", source)
        self.assertIn("part.Touched:Connect(onVehicleTouched)", source)


class RagdollTests(unittest.TestCase):
    def test_driver_ragdoll_uses_ball_socket_constraints(self):
        source = read_source(SERVER / "RagdollController.lua")
        self.assertIn("BallSocketConstraint", source)
        self.assertIn('part:FindFirstAncestorOfClass("Accessory")', source)
        self.assertIn("part.Massless = true", source)
        self.assertIn("Motor6D", source)
        self.assertIn("EnableRagdoll", source)
        self.assertIn("SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)", source)
        self.assertIn("PlatformStand = true", source)
        self.assertIn("ReleaseFromVehicle", source)
        self.assertNotIn("function RagdollController.Recover", source)
        self.assertNotIn("GettingUp)", source)


class CombatTests(unittest.TestCase):
    def test_melee_loadouts_are_physical_and_lasso_uses_rope_constraint(self):
        source = read_source(SERVER / "CombatController.lua")
        for weapon in ("DualSwords", "DualAxes", "Staff", "Lasso"):
            with self.subTest(weapon=weapon):
                self.assertIn(weapon, source)
        self.assertIn("Touched", source)
        self.assertIn("RopeConstraint", source)
        self.assertIn("ApplyImpulse", source)
        self.assertIn("isActiveDriver", source)
        self.assertIn('player:GetAttribute("InLobby") == true', source)
        self.assertIn('player:GetAttribute("VehicleDestroyed") == true', source)
        self.assertIn('model:GetAttribute("DriverUserId") ~= player.UserId', source)
        self.assertIn("humanoid.Health > 0", source)
        self.assertIn("distance * 0.8", source)

    def test_loadout_selection_is_server_validated(self):
        server = read_source(SERVER / "LoadoutController.lua")
        client = read_source(CLIENT / "Loadout.client.lua")
        self.assertIn("OnServerEvent", server)
        self.assertIn("FireServer", client)
        self.assertIn("SelectionPanel", client)
        self.assertIn("CharacterPreview", client)
        self.assertIn("VehicleDefinitions", server)
        self.assertIn('GetAttribute("InLobby") ~= true', server)
        self.assertNotIn("player:LoadCharacter()", server)
        main = read_source(SERVER / "main.server.lua")
        self.assertIn("Players.CharacterAutoLoads = false", main)
        self.assertIn('"RequestPlay"', main)
        combat = read_source(SERVER / "CombatController.lua")
        self.assertIn("CombatController.IsValidWeapon", server)
        self.assertIn("DualSwords", combat)
        self.assertIn("Lasso", combat)
        self.assertIn('player:GetAttribute("SelectedWeapon") ~= "Lasso"', combat)


class SkillAndMatchTests(unittest.TestCase):
    def test_vehicle_skills_have_server_cooldown_and_effects(self):
        source = read_source(SERVER / "SkillController.lua")
        self.assertIn("OnServerEvent", source)
        self.assertIn("cooldownUntil", source)
        self.assertIn("WaterSpill", source)
        self.assertIn("Vector3.new(0, 0, 5)", source)
        self.assertIn("CFrame.new(spillPosition.X, 0.06, spillPosition.Z)", source)
        self.assertIn('vehicle:SetAttribute("SlipperyUntil", now + 2)', source)
        self.assertIn("root:ApplyImpulse(direction.Unit * root.AssemblyMass * 8)", source)
        self.assertIn("WheelieGuard", source)
        self.assertIn("groundedRearWheels < 2", source)
        self.assertNotIn("ApplyAngularImpulse", source)
        self.assertIn("now + 1.0", source)
        self.assertIn("Drift", source)
        self.assertNotIn("chassis:ApplyImpulse(chassis.CFrame.LookVector", source)
        physics = read_source(SERVER / "VehiclePhysics.lua")
        self.assertIn("maxSpeed *= 1.35", physics)
        self.assertIn('vehicleModel:GetAttribute("SlipperyUntil")', physics)
        self.assertIn("local lateralGrip = slippery and 0.12", physics)
        self.assertIn("local planarVelocity = Vector3.new(velocity.X, 0, velocity.Z)", physics)
        self.assertIn("local lateralVelocity = planarVelocity - forward * forwardSpeed", physics)
        self.assertIn("chassis.CFrame.RightVector * mass * 8", physics)
        controls = read_source(CLIENT / "VehicleControls.client.lua")
        self.assertIn("table.clear(held)", controls)
        self.assertIn('Name = "MovementJoystick"', controls)
        self.assertIn("setStick(screenPosition)", controls)
        self.assertIn("stickVector = Vector2.zero", controls)
        self.assertIn('Name = "CameraLockToggle"', controls)
        self.assertIn("cameraLock and 0 or math.clamp(x, -1, 1)", controls)
        self.assertIn("remote:FireServer(throttle, steer, 0, cameraYaw, cameraLock)", controls)
        self.assertIn("GuiService.TouchControlsEnabled = not active", controls)
        self.assertIn("UserInputService.TouchMoved", controls)
        self.assertIn('(player:GetAttribute("DriverHP") or 100) > 0', controls)
        self.assertIn('[Enum.KeyCode.S] = "back"', controls)
        self.assertNotIn('[Enum.KeyCode.Space] = "brake"', controls)
        self.assertIn("ActiveDuration", read_source(SERVER / "VehicleDefinitions.lua"))
        hud = read_source(CLIENT / "HUD.client.lua")
        self.assertIn("DRIVER HP", hud)
        self.assertIn("VEHICLE", hud)
        self.assertIn("VehicleDestroyed", hud)

    def test_match_eliminates_on_hp_or_out_of_bounds_and_tracks_winner(self):
        source = read_source(SERVER / "MatchController.lua")
        self.assertIn("humanoid.Died", source)
        self.assertIn("arenaRadius", source)
        self.assertIn("task.delay(10", source)
        self.assertIn("LastSurvivor", source)
        self.assertIn("scheduleNextRound", source)
        self.assertIn("task.delay(10", source)


if __name__ == "__main__":
    unittest.main()


class LobbyAndVehicleFoundationTests(unittest.TestCase):
    def test_lobby_is_default_and_play_is_explicit(self):
        main = read_source(SERVER / "main.server.lua")
        self.assertIn('SetAttribute("InLobby", true)', main)
        self.assertIn('"RequestPlay"', main)
        self.assertIn("requestPlay.OnServerEvent", main)
        self.assertNotIn("task.spawn(spawnPlayerVehicle, player, player.Character)", main)
        self.assertIn("LobbyScene", main)
        self.assertIn("updateLobbyShowcase", main)
        self.assertIn("isPreview", read_source(SERVER / "VehicleFactory.lua"))

    def test_lobby_ui_has_fullscreen_scene_overlay_and_navigation(self):
        lobby = read_source(CLIENT / "Lobby.client.lua")
        for token in ("Loadout", "Setting", "Store", "PLAY", "UDim2.new(1, 0, 0, 54)", "DisplayOrder", "RequestPlay", "CameraType.Custom"):
            self.assertIn(token, lobby)
        loadout = read_source(CLIENT / "Loadout.client.lua")
        for token in ("Back", "Preview", "SelectedVehicle", "SelectedWeapon", "SelectLoadout", "event:FireServer(selectedVehicle, selectedWeapon)"):
            self.assertIn(token, loadout)

    def test_vehicle_drive_is_custom_and_suspension_is_four_corner(self):
        factory = read_source(SERVER / "VehicleFactory.lua")
        physics = read_source(SERVER / "VehiclePhysics.lua")
        self.assertNotIn("Instance.new(\"VehicleSeat\")", factory)
        self.assertIn("DriveVehicle", read_source(SERVER / "main.server.lua"))
        self.assertIn('Instance.new("PrismaticConstraint")', factory)
        self.assertIn('Instance.new("SpringConstraint")', factory)
        self.assertIn('travel.LimitsEnabled = true', factory)
        self.assertIn('spring.Damping = springDamping', factory)
        self.assertIn("GetAttribute(\"DriveThrottle\")", physics)
        self.assertIn("GetAttribute(\"DriveSteer\")", physics)
        self.assertIn("GetAttribute(\"DriveBrake\")", physics)
        main = read_source(SERVER / "main.server.lua")
        self.assertIn('player:GetAttribute("VehicleDestroyed") == true', main)
        self.assertIn('player:SetAttribute("DriveBrake", 1)', main)
        self.assertIn("noChassisCollision.Part0 = bodyPart", main)
        self.assertIn("noChassisCollision.Part1 = chassis", main)
        self.assertIn("local targetSpeed = (brake > 0 or speedLimited) and 0 or -motorThrottle * maxSpeed / wheelRadius", physics)
        self.assertIn('steeringServo.TargetAngle = steer * 30', physics)
        self.assertIn("local speedLimited =", physics)
        self.assertIn("or speedLimited", physics)
        self.assertIn("local targetSpeed = (brake > 0 or speedLimited) and 0", physics)
        self.assertIn('wheel:GetAttribute("GripValue")', physics)
        self.assertIn("spring.FreeLength = 0.65", factory)
        self.assertIn('"SteeringServo_" .. corner.name', factory)
        self.assertIn("driveForce.Force = lateralForce", physics)
        self.assertNotIn("applySuspension", physics)
        self.assertIn("PreviewVehicle", read_source(CLIENT / "Loadout.client.lua"))

    def test_driver_is_not_sat_in_vehicle_seat_before_ragdoll(self):
        main = read_source(SERVER / "main.server.lua")
        self.assertNotIn("seat:Sit(humanoid)", main)
        self.assertIn("EnableRagdoll", main)
        ragdoll = read_source(SERVER / "RagdollController.lua")
        self.assertIn('part.CanCollide = part.Name ~= "HumanoidRootPart"', ragdoll)

    def test_driver_stays_ragdolled_after_vehicle_destruction(self):
        damage = read_source(SERVER / "DamageController.lua")
        ragdoll = read_source(SERVER / "RagdollController.lua")
        main = read_source(SERVER / "main.server.lua")
        self.assertIn("RagdollController.ReleaseFromVehicle(character)", damage)
        self.assertNotIn("RagdollController.Recover", damage)
        self.assertIn("BallSocketConstraint", ragdoll)
        self.assertIn("GettingUp, false", ragdoll)
        self.assertIn("PlatformStand = true", ragdoll)
        self.assertIn("RagdollController.EnableRagdoll(character)", main)
        self.assertNotIn("task.wait(0.15)", main)
        self.assertNotIn("seat:Sit(humanoid)", main)



class VehicleMechanicsRegressionTests(unittest.TestCase):
    def test_wheels_are_independent_hinged_motor_assemblies(self):
        factory = read_source(SERVER / "VehicleFactory.lua")
        physics = read_source(SERVER / "VehiclePhysics.lua")
        self.assertIn('Instance.new("HingeConstraint")', factory)
        self.assertIn('hinge.ActuatorType = (isPreview or not driveWheel) and Enum.ActuatorType.None or Enum.ActuatorType.Motor', factory)
        self.assertIn('local driveWheel = not (isWheelchair and isFrontWheel)', factory)
        self.assertIn('wheel.CanCollide = not isPreview', factory)
        self.assertIn('Instance.new("NoCollisionConstraint")', factory)
        self.assertIn("chassisNoCollision.Part0 = chassis", factory)
        self.assertIn("chassisNoCollision.Part1 = wheel", factory)
        self.assertIn('wheel.Massless = false', factory)
        self.assertIn('hinge:SetAttribute("WheelRadius", wheelRadius)', factory)
        self.assertIn('steeringPivot.Name = isWheelchair and ("CasterSwivel_" .. corner.name)', factory)
        self.assertIn("hinge.Parent = carrier", factory)
        self.assertIn("local driveWheel = not (isWheelchair and isFrontWheel)", physics)
        self.assertIn("local differentialAmount = math.clamp(config.TurnAcceleration / 90, 0.2, 0.4)", physics)
        self.assertIn("local travelDirection = motorThrottle < 0 and -1 or 1", physics)
        self.assertNotIn("local wheelY = wheelRadius", factory)
        self.assertIn('hinge:GetAttribute("WheelRadius")', physics)
        self.assertNotIn('"LargeWheel"', factory)
        self.assertIn("item:CanSetNetworkOwnership()", factory)
        self.assertIn("item:SetNetworkOwner(nil)", factory)
        self.assertIn("hinge.AngularVelocity = targetSpeed", physics)
        self.assertIn('Instance.new("PrismaticConstraint")', factory)
        self.assertNotIn('makeVisualPart(\n                    model, chassis, "RoadWheel"', factory)

    def test_suspension_damping_and_driver_support_do_not_fight_the_tires(self):
        factory = read_source(SERVER / "VehicleFactory.lua")
        self.assertIn(") * 1.1", factory)
        self.assertIn('hinge.MotorMaxAcceleration = 45', factory)
        self.assertIn('supportNoCollision.Part0 = seatSupport', factory)
        self.assertIn('supportNoCollision.Part1 = wheel', factory)
        self.assertIn('supportNoCollision.Name = "NoSeatSupportTireCollision_" .. corner.name', factory)

    def test_upright_torque_restores_tilt_and_jump_is_grounded_and_bounded(self):
        physics = read_source(SERVER / "VehiclePhysics.lua")
        skill = read_source(SERVER / "SkillController.lua")
        self.assertIn('chassis.CFrame.UpVector:Cross(Vector3.yAxis)', physics)
        self.assertIn("if uprightDot < -0.95 then", physics)
        self.assertIn("local tiltAngularVelocity = angularVelocity - yawVelocity", physics)
        self.assertNotIn("- chassis.AssemblyAngularVelocity * mass * config.Stability * 1.5", physics)
        self.assertIn("local rollingDrag = -forward * forwardSpeed * mass * (slippery and 0.002 or 0.012)", physics)
        self.assertIn("uprightAxis = chassis.CFrame.RightVector", physics)
        self.assertIn("tiltAngularVelocity * mass * config.Stability * 1.5", physics)
        self.assertIn('mass * 22', skill)
        self.assertIn('ground.Instance.Name == "ArenaFloor"', skill)
        self.assertIn("if groundedWheels < 3 then return end", skill)
        self.assertIn("chassis.CFrame.UpVector:Dot(Vector3.yAxis) < 0.6", skill)
        self.assertNotIn('mass * 72', skill)

    def test_vehicle_chassis_are_low_profile_for_stability(self):
        source = read_source(SERVER / "VehicleDefinitions.lua")
        self.assertIn('ChassisSize = Vector3.new(6.5, 1.8, 6.5)', source)
        main = read_source(SERVER / "main.server.lua")
        self.assertIn("config.ChassisSize.Y / 2 + 1.0", main)
        factory = read_source(SERVER / "VehicleFactory.lua")
        self.assertIn("wheelRadius - (config.ChassisSize.Y / 2 + 1.0)", factory)
        self.assertIn("DumpsterBody", factory)
        self.assertNotIn('"TrashCanBody"', factory)
        self.assertNotIn("SeatOffsetY = 3", source)
        self.assertIn("SPAWN_RADIUS, 0,", main)
        self.assertNotIn('ChassisSize = Vector3.new(6, 5, 6)', source)


class MeleeVehicleDamageTests(unittest.TestCase):
    def test_melee_hits_damage_enemy_vehicle_but_not_owner_vehicle(self):
        source = read_source(SERVER / "CombatController.lua")
        self.assertIn("target:GetAttribute(\"VehicleName\") ~= nil", source)
        self.assertIn('target:GetAttribute("DriverUserId") == ownerPlayer.UserId', source)
        self.assertIn("DamageController.DamageVehicle(target, damage)", source)
        self.assertIn("DamageController.DamageHumanoid(targetHumanoid, damage)", source)
        self.assertIn('ownerPlayer:GetAttribute("VehicleDestroyed") == true', source)
        self.assertIn('ownerPlayer:GetAttribute("InLobby") == true', source)
        self.assertIn("bindWeaponHit(sword, player, character)", source)
        self.assertIn("bindWeaponHit(blade, player, character)", source)
        self.assertIn("bindWeaponHit(staff, player, character)", source)


class RoundResetRegressionTests(unittest.TestCase):
    def test_round_reset_clears_old_participants_before_loading_lobby_characters(self):
        source = read_source(SERVER / "MatchController.lua")
        reset_start = source.index("task.delay(10, function()")
        reset_end = source.index("roundResetScheduled = false", reset_start)
        reset_block = source[reset_start:reset_end]
        self.assertIn("for player in pairs(alive) do alive[player] = nil end", reset_block)
        self.assertIn("for player in pairs(participants) do participants[player] = nil end", reset_block)
        self.assertLess(reset_block.index("alive[player] = nil"), reset_block.index("player:LoadCharacter()"))
        self.assertLess(reset_block.index("participants[player] = nil"), reset_block.index("player:LoadCharacter()"))


class BoundaryEliminationReasonTests(unittest.TestCase):
    def test_out_of_bounds_reason_is_recorded_before_humanoid_died_fires(self):
        source = read_source(SERVER / "main.server.lua")
        boundary_start = source.index('if isOutside(chassis and chassis.Position) or isOutside(root and root.Position) then')
        boundary_end = source.index("\n            end", boundary_start)
        boundary_block = source[boundary_start:boundary_end]
        self.assertLess(boundary_block.index('MatchController.Eliminate(player, "OutOfBounds")'), boundary_block.index("humanoid.Health = 0"))


class FloppyRagdollRegressionTests(unittest.TestCase):
    def test_default_avatar_animation_is_disabled_and_body_uses_loose_ball_sockets(self):
        source = read_source(SERVER / "RagdollController.lua")
        self.assertIn('character:FindFirstChild("Animate")', source)
        self.assertIn("animate.Disabled = true", source)
        self.assertIn("socket.MaxFrictionTorque = 0", source)
        self.assertIn("socket.Restitution = 0", source)
        self.assertIn("socket.UpperAngle = 100", source)
        self.assertIn("socket.UpperAngle = 125", source)
        self.assertIn("socket.TwistLowerAngle = -85", source)
        self.assertIn('joint.Name:gsub("%s+", "")', source)
        self.assertIn('jointName == "RootJoint"', source)
        self.assertIn('Instance.new("NoCollisionConstraint")', source)
        self.assertIn('noJointCollision.Part0 = joint.Part0', source)
        self.assertIn('noJointCollision.Part1 = joint.Part1', source)
        self.assertIn("humanoid:ChangeState(Enum.HumanoidStateType.Physics)", source)
        self.assertNotIn("joint.Enabled = true", source)
        self.assertNotIn("Motor6D:Destroy()", source)


class SkillAuthorizationRegressionTests(unittest.TestCase):
    def test_vehicle_skills_reject_lobby_dead_destroyed_or_foreign_vehicle_drivers(self):
        source = read_source(SERVER / "SkillController.lua")
        self.assertIn("local function isActiveDriver(player, record)", source)
        self.assertIn('player:GetAttribute("InLobby") == true', source)
        self.assertIn('player:GetAttribute("VehicleDestroyed") == true', source)
        self.assertIn('(player:GetAttribute("DriverHP") or 100) <= 0', source)
        self.assertIn('model:GetAttribute("DriverUserId") ~= player.UserId', source)
        self.assertIn("humanoid.Health > 0", source)
        self.assertIn("if not isActiveDriver(player, record) then return end", source)
        self.assertIn("cooldownUntil[player] = nil", source)


class MobileDrivingControlRegressionTests(unittest.TestCase):
    def test_mobile_uses_one_left_joystick_and_optional_camera_heading_lock(self):
        controls = read_source(CLIENT / "VehicleControls.client.lua")
        self.assertIn('Name = "MovementJoystick"', controls)
        self.assertIn('Name = "CameraLockToggle"', controls)
        self.assertIn("UserInputService.TouchEnabled", controls)
        self.assertIn("cameraYaw = math.atan2(-look.X, -look.Z)", controls)
        self.assertIn("remote:FireServer(throttle, steer, 0, cameraYaw, cameraLock)", controls)
        self.assertNotIn('makeButton("gas"', controls)
        self.assertNotIn('makeButton("brake"', controls)

    def test_server_validates_camera_lock_payload_and_physics_tracks_heading(self):
        main = read_source(SERVER / "main.server.lua")
        physics = read_source(SERVER / "VehiclePhysics.lua")
        self.assertIn("typeof(cameraYaw) ~= \"number\"", main)
        self.assertIn("typeof(cameraLock) ~= \"boolean\"", main)
        self.assertIn('SetAttribute("DriveCameraYaw"', main)
        self.assertIn('GetAttribute("DriveCameraLock") == true', physics)
        self.assertIn("targetForward", physics)
        self.assertIn("headingError", physics)


class SeatedRagdollPoseTests(unittest.TestCase):
    def test_mounted_ragdoll_folds_hips_and_knees_before_socket_creation(self):
        source = read_source(SERVER / "RagdollController.lua")
        self.assertIn('jointName == "LeftHip" or jointName == "RightHip"', source)
        self.assertIn('jointName == "LeftKnee" or jointName == "RightKnee"', source)
        self.assertIn("math.rad(78)", source)
        self.assertIn("math.rad(-92)", source)
        self.assertIn("joint.Part1.CFrame = joint.Part0.CFrame * joint.C0 * joint.C1:Inverse()", source)
        self.assertLess(source.index("math.rad(78)"), source.index('Instance.new("BallSocketConstraint")'))


class DriverMountCollisionSupportTests(unittest.TestCase):
    def test_vehicle_has_a_collidable_seat_support_separate_from_chassis(self):
        factory = read_source(SERVER / "VehicleFactory.lua")
        main = read_source(SERVER / "main.server.lua")
        self.assertIn('seatSupport.Name = "DriverSeatSupport"', factory)
        self.assertIn("seatSupport.CanCollide = not isPreview", factory)
        self.assertIn("seatSupport.Massless = true", factory)
        self.assertIn("weldParts(chassis, seatSupport)", factory)
        self.assertIn("noChassisCollision.Part1 = chassis", main)
        self.assertNotIn('noChassisCollision.Part1 = seatSupport', main)


class IndividualDeathFlowTests(unittest.TestCase):
    def test_death_screen_has_countdown_and_both_player_choices(self):
        ui = read_source(CLIENT / "DeathScreen.client.lua")
        self.assertIn('Name = "MadWheelDeathScreen"', ui)
        self.assertIn('makeButton("Respawn", "RESPAWN NOW"', ui)
        self.assertIn('makeButton("ReturnToLobby", "RETURN TO LOBBY"', ui)
        self.assertIn('FireServer("Respawn")', ui)
        self.assertIn('FireServer("Lobby")', ui)
        self.assertIn("Workspace:GetServerTimeNow()", ui)

    def test_server_owns_auto_respawn_and_validates_elimination_actions(self):
        main = read_source(SERVER / "main.server.lua")
        match = read_source(SERVER / "MatchController.lua")
        self.assertIn('getRemote("MadWheelDeathAction")', main)
        self.assertIn('task.delay(10, function()', main)
        self.assertIn('handleDeathAction(player, "Respawn")', main)
        self.assertIn('action ~= "Respawn" and action ~= "Lobby"', main)
        self.assertIn('Workspace:GetAttribute("MatchState") == "Finished"', main)
        self.assertIn('SetAttribute("EliminatedAt", Workspace:GetServerTimeNow())', match)
        self.assertIn('SetAttribute("Eliminated", false)', match)


class DeathActionDebounceTests(unittest.TestCase):
    def test_first_death_action_is_not_rejected_by_initial_debounce(self):
        source = read_source(SERVER / "main.server.lua")
        self.assertIn("(deathActionAt[player] or -math.huge)", source)


class CombatHudLayoutTests(unittest.TestCase):
    def test_hud_separates_health_and_durability_with_responsive_panel(self):
        hud = read_source(CLIENT / "HUD.client.lua")
        self.assertIn('Text = "MADWHEEL  /  COMBAT STATUS"', hud)
        self.assertIn("DRIVER HP", hud)
        self.assertIn("VEHICLE", hud)
        self.assertIn("local function updateLayout()", hud)
        self.assertIn("math.clamp(camera.ViewportSize.X * 0.68, 220, 270)", hud)
        self.assertIn("fill.BackgroundColor3 = Color3.fromRGB(235, 75, 65)", hud)

    def test_camera_lock_button_does_not_overlap_skill_and_lasso_controls(self):
        controls = read_source(CLIENT / "VehicleControls.client.lua")
        combat = read_source(CLIENT / "CombatControls.client.lua")
        self.assertIn('lockButton.Position = UDim2.new(1, -18, 1, -164)', controls)
        self.assertIn('UDim2.new(1, -18, 1, -22)', combat)
        self.assertIn('UDim2.new(1, -18, 1, -92)', combat)

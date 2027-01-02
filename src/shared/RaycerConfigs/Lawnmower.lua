-- MadWheel tune overrides for Raycer. Keep the Raycer physics core unchanged.
-- The mower is a low, light walk-behind chassis: cap acceleration and speed,
-- and use short, well-damped suspension to prevent spring-launching the driver.
return {
	MAX_SPEED = 36,
	REVERSE_SPEED = 16,
	ACCELERATION = 18,
	BRAKE_DECELERATION = 28,
	COAST_DECELERATION = 9,
	STEER_ANGLE = 27,
	HIGH_SPEED_STEER_ANGLE = 9,
	STEER_SPEED = 3.2,
	GRIP = 1.25,
	SLIP_RATE = 24,
	SUSPENSION_TRAVEL = 0.55,
	SUSPENSION_FREQUENCY = 2.4,
	SUSPENSION_DAMPING = 1.05,
	FLIP_DELAY = 2.2,
}

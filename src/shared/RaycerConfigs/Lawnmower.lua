-- MadWheel tune overrides for Raycer. Keep the Raycer physics core unchanged.
return {
	MAX_SPEED = 58,
	REVERSE_SPEED = 24,
	ACCELERATION = 39,
	BRAKE_DECELERATION = 52,
	COAST_DECELERATION = 14,
	STEER_ANGLE = 32,
	HIGH_SPEED_STEER_ANGLE = 12,
	STEER_SPEED = 4.8,
	GRIP = 1.1,
	SLIP_RATE = 24,
	-- More suspension travel keeps the rear wheels planted as the chassis
	-- crosses the bowl's changing tangent; lower frequency and higher damping
	-- reduce the sharp spring rebound seen in the live playtest.
	SUSPENSION_TRAVEL = 0.68,
	SUSPENSION_FREQUENCY = 2.8,
	SUSPENSION_DAMPING = 0.86,
	FLIP_DELAY = 9999,
}

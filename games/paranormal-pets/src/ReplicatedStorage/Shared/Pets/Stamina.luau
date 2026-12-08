--!strict
-- Shared/Pets/Stamina: the stamina math, with no Roblox calls, so it can be tested outside Studio.
-- The SERVER runs it to decide your real stamina and speed. YOUR CLIENT runs the same math every frame so the bar
-- and your speed react instantly (prediction), then nudges toward the server's number when it arrives (reconcile).

export type Config = {
	Max: number,
	DrainPerSecond: number,
	RegenPerSecond: number,
	RegenDelay: number,
	MinToStart: number,
}

export type State = {
	value: number, -- 0..Max
	sprinting: boolean,
	regenWait: number, -- seconds left before stamina starts coming back
	exhausted: boolean, -- ran out: you must let go of sprint before you can start again (no stutter-sprinting)
}

local Stamina = {}

-- Makes a full, not-sprinting state.
function Stamina.new(cfg: Config): State
	return { value = cfg.Max, sprinting = false, regenWait = 0, exhausted = false }
end

-- Moves the state forward by dt seconds. wantsSprint = the sprint input is on; moving = the dog is walking.
-- Changes the state in place and returns it.
function Stamina.step(state: State, cfg: Config, wantsSprint: boolean, moving: boolean, dt: number): State
	dt = math.clamp(dt, 0, 1) -- a long frame hitch never drains or fills more than 1 second's worth

	-- Letting go of sprint clears the out-of-breath lock.
	if not wantsSprint then
		state.exhausted = false
	end

	-- Start sprinting only with enough stamina, so the bar can't flicker on and off at empty.
	if not state.sprinting and wantsSprint and moving and not state.exhausted and state.value >= cfg.MinToStart then
		state.sprinting = true
	end

	-- Stop when the player lets go, stands still, or runs out.
	if state.sprinting and (not wantsSprint or not moving) then
		state.sprinting = false
		state.regenWait = cfg.RegenDelay
	end

	if state.sprinting then
		state.value = math.max(0, state.value - cfg.DrainPerSecond * dt)
		if state.value <= 0 then
			state.sprinting = false
			state.exhausted = true
			state.regenWait = cfg.RegenDelay
		end
	elseif state.regenWait > 0 then
		state.regenWait = math.max(0, state.regenWait - dt)
	else
		state.value = math.min(cfg.Max, state.value + cfg.RegenPerSecond * dt)
	end
	return state
end

-- Blends the client's predicted value toward the server's. A big gap snaps; a small gap eases.
function Stamina.reconcile(predicted: number, server: number, threshold: number, blend: number): number
	if math.abs(predicted - server) > threshold then
		return server
	end
	return predicted + (server - predicted) * math.clamp(blend, 0, 1)
end

-- The walk speed for this state.
function Stamina.speed(state: State, walkSpeed: number, sprintSpeed: number): number
	return if state.sprinting then sprintSpeed else walkSpeed
end

return Stamina

-- Robin's Speed Limiter (in the car): when the car comes close to the set speed, the throttle is trimmed so it
-- settles at the limit (like the built-in cruise control, through electrics.values.throttleOverride). Rolling
-- downhill more than a few km/h over the limit, the brakes are applied gently. Not active while reversing.
local M = {}

local enabled = false
local limit = 80 / 3.6        -- m/s
-- controller, tuned in a simulation with engine lag and noisy speed so it holds steady instead of pumping:
-- gentle gains, it eases off by where the speed is heading, and the throttle closes quickly but opens slowly
local KP, KI = 0.25, 0.35     -- throttle per m/s of speed error, and per m/s*s
local T_PRED = 0.7            -- s: looks this far ahead at the speed it's heading for
local ZONE = 5.0              -- m/s below the limit where the limiter starts to work (about 18 km/h)
local MARGIN = 0.15           -- aims this much under the limit (m/s)
local RATE_UP, RATE_DOWN = 0.8, 5.0   -- how fast the allowed throttle may open / close (per second), at 60 km/h and up
local SOFT_BELOW = 16.7       -- m/s (60 km/h): slower than this, throttle changes get softer (low gears jolt and
                              -- automatic gearboxes hunt between gears) and it looks further ahead instead
local DEADBAND = 0.015        -- throttle changes smaller than this are ignored (no constant little pulses)
local BK, BKI, BRAKE_ON = 0.3, 0.4, 0.3   -- downhill brake: per m/s over, building up, from this far over (m/s)
local integ, bInteg = 0, 0
local engaged = false
local accel, prevSpeed = 0, nil
local thrOut = 1               -- the throttle cap actually applied (rate limited)
local offTime = 0              -- how long the throttle has been closed
local ownThrottle, ownBrake = false, false
local limiting = false
local effLimit = nil         -- the limit used right now: eases down to a lower limit at DECEL
local DECEL = 1.6             -- m/s2: slowing down to a lower limit like a calm driver would

local function release()
  if ownThrottle then electrics.values.throttleOverride = nil; ownThrottle = false end
  if ownBrake then electrics.values.brakeOverride = nil; ownBrake = false end
  engaged = false
end

local function report(now)
  if now ~= limiting then
    limiting = now
    obj:queueGameEngineLua('if extensions.robinSpeedLimiter then extensions.robinSpeedLimiter.report(' .. tostring(now) .. ') end')
  end
end

local function reversing()
  local vc = controller and controller.mainController
  if vc and vc.isArcadeSwitched then return true end
  local gi = electrics.values.gearIndex
  return gi ~= nil and gi < 0
end

function M.set(on, limitMs)
  local was = enabled
  enabled = on and true or false
  limit = math.max(1, tonumber(limitMs) or limit)
  if not enabled then release(); report(false); effLimit = nil; return end
  -- switched on, or the limit lowered below your speed: come down to it smoothly (not with a hard brake)
  local speed = math.abs(electrics.values.airspeed or electrics.values.wheelspeed or 0)
  if not was or not effLimit then effLimit = math.max(limit, speed) end
  if limit > effLimit then effLimit = limit end
end

function M.updateGFX(dt)
  if not enabled or dt <= 0 then return end
  local speed = math.abs(electrics.values.airspeed or electrics.values.wheelspeed or 0)
  -- smoothed acceleration (calm filter: wheel and body vibration would make it jumpy)
  if prevSpeed then accel = accel + ((speed - prevSpeed) / dt - accel) * math.min(1, dt * 4) end
  prevSpeed = speed
  local pedal = math.min(math.max(input.throttle or 0, 0), 1)
  local pedalBrake = math.min(math.max(input.brake or 0, 0), 1)
  effLimit = effLimit or limit
  if effLimit > limit then effLimit = math.max(limit, math.min(effLimit, speed + 0.5) - DECEL * dt) else effLimit = limit end
  local lim = effLimit
  local soft = math.min(1, math.max(0.35, speed / SOFT_BELOW))
  local heading = speed + math.max(0, accel) * (T_PRED + 1.2 * (1 - soft))
  local err = (lim - MARGIN) - heading

  if reversing() or err > ZONE then
    release(); bInteg = 0; thrOut = 1; offTime = 0; report(false)
    return
  end

  -- close to (or over) the limit: the most throttle allowed
  if not engaged then
    integ = math.min(math.max(pedal - KP * err, 0), 1)   -- start from the pedal you're pressing: no jolt
    thrOut = pedal
    engaged = true
  end
  integ = math.min(math.max(integ + KI * err * dt, 0), 1)
  local cap = math.min(math.max(KP * err + integ, 0), 1)
  local target = math.min(pedal, cap)
  local d = target - thrOut
  if math.abs(d) < DEADBAND and target > 0.001 and target < pedal then d = 0 end
  thrOut = thrOut + math.max(-RATE_DOWN * soft * dt, math.min(RATE_UP * math.max(0.5, soft) * dt, d))
  if pedal < thrOut then thrOut = pedal end          -- lifting off always works at once
  electrics.values.throttleOverride = thrOut
  ownThrottle = true

  -- still too fast with the throttle closed for a moment (downhill): brake gently; your own braking always wins
  local over = speed - lim
  offTime = thrOut <= 0.02 and offTime + dt or 0
  local braking = offTime > 0.4 and over > BRAKE_ON
  if braking then bInteg = math.min(bInteg + BKI * over * dt, 0.4) else bInteg = math.max(0, bInteg - dt) end
  local brk = (braking or bInteg > 0) and math.min(0.4, math.max(0, BK * (over - BRAKE_ON)) + bInteg) or 0
  if brk > 0.005 then
    electrics.values.brakeOverride = math.max(pedalBrake, brk)
    ownBrake = true
  elseif ownBrake then
    electrics.values.brakeOverride = nil; ownBrake = false
  end

  report(pedal > thrOut + 0.05 or brk > 0.02)
end

function M.onReset() release(); effLimit = nil; thrOut, offTime = 1, 0; integ, bInteg, accel, prevSpeed = 0, 0, 0, nil; report(false) end
function M.onExtensionUnloaded() release() end

return M

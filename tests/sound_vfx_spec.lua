package.path = "scripts/?.lua;scripts/?/init.lua;" .. package.path

local passed, failed = 0, 0
local function check(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("OK   " .. name)
    else
        failed = failed + 1
        print("FAIL " .. name .. "\n  " .. tostring(err))
    end
end

local function makeBridgeEnv()
    local now = 0.0
    local camX, camY = 0.0, 0.0
    local nextHandle = 100
    local sounds = {}
    local timers = {}
    local fileDurations = {
        ["Units\\Orc\\HeroTaurenChieftain\\WarStompBirth1.wav"] = 1450,
        ["Abilities\\Spells\\Other\\BreathOfFire\\BreathOfFire1.wav"] = 1800,
    }

    local mockJass = {
        CreateTimer = function()
            nextHandle = nextHandle + 1
            return { id = nextHandle, elapsed = 0 }
        end,
        TimerStart = function(t, dur, periodic, cb)
            if dur >= 100000 then
                t._clock = true
                return
            end
            timers[#timers + 1] = { at = now + dur, cb = cb, cancelled = false }
        end,
        TimerGetElapsed = function(t)
            return t._clock and now or 0
        end,
        PauseTimer = function() end,
        DestroyTimer = function() end,
        GetSoundFileDuration = function(path)
            return fileDurations[path] or 0
        end,
        CreateSound = function(path, looping, is3D, stopOor, fi, fo, eax)
            nextHandle = nextHandle + 1
            local s = {
                id = nextHandle,
                path = path,
                looping = looping,
                is3D = is3D,
                stopOor = stopOor,
                eax = eax,
                duration = 0,
                channel = nil,
                pitch = nil,
                volume = nil,
                started = false,
                stopped = false,
                killed = false,
            }
            sounds[#sounds + 1] = s
            return s
        end,
        SetSoundDuration = function(s, d) s.duration = d end,
        SetSoundChannel = function(s, c) s.channel = c end,
        SetSoundPitch = function(s, p) s.pitch = p end,
        SetSoundVolume = function(s, v) s.volume = v end,
        StartSound = function(s) s.started = true end,
        StopSound = function(s, kill, fade) s.stopped = true; s.killed = kill == true end,
        KillSoundWhenDone = function(s) s.killed = true end,
        GetCameraTargetPositionX = function() return camX end,
        GetCameraTargetPositionY = function() return camY end,
        GetHandleId = function(h) return type(h) == "table" and (h.id or 1) or 1 end,
    }

    package.loaded["xg.init"] = {
        jass = mockJass,
        japi = {},
        Timer = {
            after = function(delay, fn)
                timers[#timers + 1] = { at = now + delay, cb = fn, cancelled = false }
                return { cancel = function() end }
            end,
        },
        Board = {},
        Sync = {},
        UI = {},
        Util = { safePairs = pairs, s2id = function(s) return s end },
        Log = { warn = function() end, info = function() end, error = function() end },
        Event = {},
    }
    package.loaded["bridge.engine_bridge"] = nil
    local Bridge = require("bridge.engine_bridge")
    local function advance(dt)
        now = now + dt
        local ran = true
        while ran do
            ran = false
            for i = 1, #timers do
                local t = timers[i]
                if not t.cancelled and t.at <= now + 1e-6 then
                    t.cancelled = true
                    t.cb()
                    ran = true
                end
            end
        end
    end
    return Bridge, sounds, function(x, y) camX, camY = x, y end, advance
end

check("Bridge.PreloadSound warms handle silently, caches duration>=600ms, and is idempotent", function()
    local Bridge, sounds = makeBridgeEnv()
    local p1 = [[Units\Orc\HeroTaurenChieftain\WarStompBirth1.wav]]
    local p2 = [[Sound\Units\Combat\MetalHeavyChopFlesh1.wav]]
    assert(Bridge.PreloadSound(p1) == true)
    assert(Bridge.PreloadSound(p1) == true) -- idempotent
    assert(Bridge.PreloadSound(p2) == true)
    assert(#sounds == 2, "expected 2 preload handles, got " .. tostring(#sounds))
    assert(sounds[1].duration == 1450, "expected real duration 1450")
    assert(sounds[1].volume == 0 and sounds[1].started and sounds[1].stopped, "preload must be silent warmup")
    assert(sounds[2].duration == 2500, "0-duration fallback must be 2500ms, not 0")
end)

check("Bridge.PlaySoundAt initializes 2D sound with duration, channel, pitch and camera spatial volume", function()
    local Bridge, sounds, setCam, advance = makeBridgeEnv()
    local path = [[Abilities\Spells\Other\BreathOfFire\BreathOfFire1.wav]]
    Bridge.PreloadSound(path)
    setCam(0, 0)

    -- Near camera (dist = 300 <= 1350): full volume
    assert(Bridge.PlaySoundAt(path, 300, 0, 60, 0.05, { volume = 124, pitch = 0.92, channel = 5 }) == true)
    local sNear = sounds[#sounds]
    assert(sNear.is3D == false, "must use reliable 2D track with local camera attenuation")
    assert(sNear.duration == 1800, "duration must be set before KillSoundWhenDone")
    assert(sNear.channel == 5 and math.abs(sNear.pitch - 0.92) < 1e-5)
    assert(sNear.volume == 124, "near camera volume should be full 124, got " .. tostring(sNear.volume))
    assert(sNear.started and sNear.killed)

    -- Mid distance (dist = 2625 -> halfway falloff)
    advance(0.10)
    assert(Bridge.PlaySoundAt(path, 2625, 0, 60, 0.05, { volume = 120 }) == true)
    local sMid = sounds[#sounds]
    assert(sMid.volume > 25 and sMid.volume < 100, "mid distance should attenuate smoothly, got " .. tostring(sMid.volume))

    -- Far off-screen (dist = 4500 >= 3900): volume 0, still creates synced handle
    advance(0.10)
    assert(Bridge.PlaySoundAt(path, 4500, 0, 60, 0.05, { volume = 120 }) == true)
    local sFar = sounds[#sounds]
    assert(sFar.volume == 0 and sFar.started, "far sound must be muted locally while keeping sync handle parity")
end)

check("Bridge.PlaySoundLayer plays immediate chords and schedules delayed follow-ups", function()
    local Bridge, sounds, setCam, advance = makeBridgeEnv()
    setCam(100, 100)
    local pA = [[Units\Orc\HeroTaurenChieftain\WarStompBirth1.wav]]
    local pB = [[Abilities\Spells\Orc\EarthQuake\EarthquakeRock.wav]]
    local pC = [[Abilities\Spells\Human\FlameStrike\FlameStrikeTargetWaveNonLoop1.wav]]
    Bridge.PreloadSound(pA)
    Bridge.PreloadSound(pB)
    Bridge.PreloadSound(pC)
    local before = #sounds

    Bridge.PlaySoundLayer({
        { path = pA, volume = 127, pitch = 0.90 },
        { path = pB, volume = 120, pitch = 0.96 },
        { path = pC, volume = 122, pitch = 0.94, delay = 0.06 },
    }, 150, 120, 70)

    assert(#sounds - before == 2, "2 immediate layers should fire right away")
    advance(0.08)
    assert(#sounds - before == 3, "delayed 3rd layer should fire after 0.06s")
    assert(sounds[#sounds].path == pC and math.abs(sounds[#sounds].pitch - 0.94) < 1e-5)
end)

check("Hero scripts use verified War3 combat/fire/dragon SFX and zero legacy Starfall/FrostNova paths", function()
    local wl = assert(io.open("scripts/modules/skills/hero_warlord.lua", "r")):read("*a")
    local dk = assert(io.open("scripts/modules/skills/hero_dragonknight.lua", "r")):read("*a")
    local rng = assert(io.open("scripts/modules/skills/hero_ranger.lua", "r")):read("*a")
    for _, src in ipairs({ wl, dk, rng }) do
        assert(not src:find("StarfallCaster1.wav", 1, true), "legacy Starfall sound still present")
        assert(not src:find("FrostNovaTarget1.wav", 1, true), "legacy FrostNova sound still present")
        assert(not src:find("ChainLightning1.wav", 1, true), "legacy ChainLightning sound still present")
        assert(not src:find("Avatar.wav", 1, true), "noisy Mountain King Avatar.wav must not be used")
        assert(src:find("PreloadSound", 1, true), "missing sound preload")
    end
    assert(wl:find("WarStompBirth1.wav", 1, true) and wl:find("MetalHeavyChopFlesh1.wav", 1, true))
    assert(dk:find("BreathOfFire1.wav", 1, true) and dk:find("BlackDragonAttack1.wav", 1, true))
end)

print(string.format("\n[sound_vfx_spec] passed=%d failed=%d", passed, failed))
if failed > 0 then
    os.exit(1)
end

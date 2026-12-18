-- ============================================================================
-- AudioService: 程序化音效与深夜网吧氛围 BGM（SoundSynth + SoundPlayer）
--   * 50ms SFX 节流防叠音爆音；手势唤醒移动 WebAudio；DWP 异步加载真实 BGM + 程序化无缝兜底
-- ============================================================================
local AudioService = {}

local BGM_ASSET_PATH = "audio/Late_Night_Netcafe_Lo-Fi_20261203064533.mp3"

-- 34 条本地仿真游戏音效静态清单（必须保留字面量完整路径，供 Maker 打包扫描）
local SFX_MANIFEST = {
    wb_click        = { path = "audio/sfx/wb_click.wav",        gain = 0.56, jitter = 0.06, fallback = "wb_click",   cd = 0.04 },
    wb_cash         = { path = "audio/sfx/wb_cash.wav",         gain = 0.76, jitter = 0.04, fallback = "wb_cash",    cd = 0.05 },
    wb_bigdrop      = { path = "audio/sfx/wb_bigdrop.wav",      gain = 0.86, jitter = 0.03, fallback = "wb_bigdrop", cd = 0.05 },
    wb_mythic       = { path = "audio/sfx/wb_mythic.wav",       gain = 0.92, jitter = 0.02, fallback = "wb_mythic",  cd = 0.06 },
    wb_crit         = { path = "audio/sfx/wb_crit.wav",         gain = 0.82, jitter = 0.05, fallback = "wb_crit",    cd = 0.04 },
    wb_alert        = { path = "audio/sfx/wb_alert.wav",        gain = 0.68, jitter = 0.03, fallback = "wb_alert",   cd = 0.05 },
    wb_eat          = { path = "audio/sfx/wb_eat.wav",          gain = 0.66, jitter = 0.04, fallback = "wb_eat",     cd = 0.05 },
    wb_phone        = { path = "audio/sfx/wb_phone.wav",        gain = 0.72, jitter = 0.02, fallback = "wb_phone",   cd = 0.05 },
    wb_upgrade      = { path = "audio/sfx/wb_upgrade.wav",      gain = 0.78, jitter = 0.03, fallback = "wb_upgrade", cd = 0.05 },
    sfx_gun_shot    = { path = "audio/sfx/sfx_gun_shot.wav",    gain = 0.78, jitter = 0.05, fallback = "wb_crit",    cd = 0.04 },
    sfx_gun_reload  = { path = "audio/sfx/sfx_gun_reload.wav",  gain = 0.72, jitter = 0.04, fallback = "wb_click",   cd = 0.05 },
    sfx_lock_latch  = { path = "audio/sfx/sfx_lock_latch.wav",  gain = 0.76, jitter = 0.04, fallback = "wb_click",   cd = 0.04 },
    sfx_chest_open  = { path = "audio/sfx/sfx_chest_open.wav",  gain = 0.80, jitter = 0.03, fallback = "wb_bigdrop", cd = 0.05 },
    sfx_sword_swing = { path = "audio/sfx/sfx_sword_swing.wav", gain = 0.74, jitter = 0.07, fallback = "wb_click",   cd = 0.04 },
    sfx_sword_clash = { path = "audio/sfx/sfx_sword_clash.wav", gain = 0.78, jitter = 0.06, fallback = "wb_crit",    cd = 0.04 },
    sfx_explosion   = { path = "audio/sfx/sfx_explosion.wav",   gain = 0.84, jitter = 0.05, fallback = "wb_bigdrop", cd = 0.05 },
    sfx_card_flip   = { path = "audio/sfx/sfx_card_flip.wav",   gain = 0.70, jitter = 0.05, fallback = "wb_click",   cd = 0.04 },
    sfx_anvil_forge = { path = "audio/sfx/sfx_anvil_forge.wav", gain = 0.84, jitter = 0.04, fallback = "wb_crit",    cd = 0.05 },
    sfx_magic_cast  = { path = "audio/sfx/sfx_magic_cast.wav",  gain = 0.78, jitter = 0.05, fallback = "wb_bigdrop", cd = 0.05 },
    sfx_dash        = { path = "audio/sfx/sfx_dash.wav",        gain = 0.72, jitter = 0.06, fallback = "wb_click",   cd = 0.04 },
    sfx_victory     = { path = "audio/sfx/sfx_victory.wav",     gain = 0.88, jitter = 0.01, fallback = "wb_mythic",  cd = 0.08 },
    sfx_party_pop   = { path = "audio/sfx/sfx_party_pop.wav",   gain = 0.80, jitter = 0.05, fallback = "wb_bigdrop", cd = 0.05 },
    sfx_rocket      = { path = "audio/sfx/sfx_rocket.wav",      gain = 0.84, jitter = 0.03, fallback = "wb_bigdrop", cd = 0.06 },
    sfx_cheer       = { path = "audio/sfx/sfx_cheer.wav",       gain = 0.82, jitter = 0.02, fallback = "wb_mythic",  cd = 0.08 },
    sfx_wood_drop   = { path = "audio/sfx/sfx_wood_drop.wav",   gain = 0.74, jitter = 0.06, fallback = "wb_click",   cd = 0.04 },
    sfx_line_clear  = { path = "audio/sfx/sfx_line_clear.wav",  gain = 0.80, jitter = 0.03, fallback = "wb_bigdrop", cd = 0.04 },
    sfx_bow_shot    = { path = "audio/sfx/sfx_bow_shot.wav",    gain = 0.74, jitter = 0.05, fallback = "wb_click",   cd = 0.04 },
    sfx_crate_smash = { path = "audio/sfx/sfx_crate_smash.wav", gain = 0.80, jitter = 0.06, fallback = "wb_crit",    cd = 0.04 },
    sfx_chain_hook  = { path = "audio/sfx/sfx_chain_hook.wav",  gain = 0.74, jitter = 0.04, fallback = "wb_click",   cd = 0.05 },
    sfx_metal_grab  = { path = "audio/sfx/sfx_metal_grab.wav",  gain = 0.78, jitter = 0.05, fallback = "wb_cash",    cd = 0.04 },
    sfx_bubble_pop  = { path = "audio/sfx/sfx_bubble_pop.wav",  gain = 0.72, jitter = 0.05, fallback = "wb_click",   cd = 0.04 },
    sfx_gem_sparkle = { path = "audio/sfx/sfx_gem_sparkle.wav", gain = 0.82, jitter = 0.03, fallback = "wb_bigdrop", cd = 0.04 },
    sfx_glass_break = { path = "audio/sfx/sfx_glass_break.wav", gain = 0.82, jitter = 0.04, fallback = "wb_crit",    cd = 0.04 },
    sfx_ball_bounce = { path = "audio/sfx/sfx_ball_bounce.wav", gain = 0.70, jitter = 0.06, fallback = "wb_click",   cd = 0.04 },
}

local sfxAssetSounds_ = {}
local sfxAssetLoading_ = {}
local sfxAssetVoices_ = {}
local sfxAssetCursor_ = 1

local defined_ = false
local inited_ = false
local soundPlayerReady_ = false
local unlocked_ = false
local paused_ = false
local gestureAwake_ = false
local bgmAssetReady_ = false
local watchdogAccum_ = 0

local bgmLoop_ = nil
local bgmSource_ = nil
local bgmSound_ = nil
local fallbackBgmSrc_ = nil
local fallbackSounds_ = {}
local fallbackVoices_ = {}
local fallbackVoiceCursor_ = 1
local rainLoop_ = nil
local audioScene_ = nil
local audioEventNode_ = nil
local audioEventSO_ = nil
local lastPlay_ = {}
local nowTime_ = 0

local prefsRef = { bgmOn = true, sfxOn = true, vibrateOn = true }

local SoundSynth, SoundPlayer

local function tryLoadLibs()
    if SoundSynth then return true end
    local ok1, s1 = pcall(require, "urhox-libs/Audio/SoundSynth")
    local ok2, s2 = pcall(require, "urhox-libs/Audio/SoundPlayer")
    if ok1 and ok2 then
        SoundSynth, SoundPlayer = s1, s2
        return true
    end
    return false
end

local function defineSounds()
    if defined_ or not SoundSynth then return end
    defined_ = true

    SoundSynth.Define("wb_click", {
        sampleRate = 24000, variants = 3, peak = 0.45,
        build = function(ctx)
            local T = ctx.toolbox
            local f = 920 + ctx.variant * 70
            return T.Chirp(ctx.sampleRate, 0.045, f, f * 1.25):Decay(0.025)
        end,
    })

    SoundSynth.Define("wb_cash", {
        sampleRate = 24000, variants = 3, peak = 0.65,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.24)
            local n = 74 + ctx.variant * 2
            buf:Mix(T.Bell(rate, T.Hz(n), 0.14), 0.0, 0.65)
            buf:Mix(T.Bell(rate, T.Hz(n + 5), 0.18), 0.06, 0.85)
            return buf
        end,
    })

    SoundSynth.Define("wb_bigdrop", {
        sampleRate = 24000, variants = 2, peak = 0.72,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.48)
            for i, note in ipairs({ 67, 71, 74, 79 }) do
                buf:Mix(T.Bell(rate, T.Hz(note), 0.24), (i - 1) * 0.065, 0.65)
            end
            return buf
        end,
    })

    SoundSynth.Define("wb_mythic", {
        sampleRate = 24000, variants = 2, peak = 0.85,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.78)
            -- 史诗大红/天价神装：六音阶华丽上行钟声 + 泛音闪烁尾音
            for i, note in ipairs({ 67, 71, 74, 79, 83, 86 }) do
                buf:Mix(T.Bell(rate, T.Hz(note), 0.34), (i - 1) * 0.068, 0.72)
            end
            buf:Mix(T.Bell(rate, T.Hz(91), 0.42), 0.36, 0.58)
            return buf
        end,
    })

    SoundSynth.Define("wb_riser", {
        sampleRate = 24000, variants = 1, peak = 0.72,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.85)
            buf:Mix(T.Chirp(rate, 0.78, 220, 880):Decay(0.55), 0.0, 0.58)
            buf:Mix(T.Bell(rate, T.Hz(64), 0.20), 0.25, 0.35)
            buf:Mix(T.Bell(rate, T.Hz(71), 0.24), 0.50, 0.48)
            buf:Mix(T.Bell(rate, T.Hz(76), 0.30), 0.72, 0.65)
            return buf
        end,
    })

    SoundSynth.Define("wb_crit", {
        sampleRate = 24000, variants = 3, peak = 0.76,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.24)
            local f = 780 + ctx.variant * 65
            buf:Mix(T.Thump(rate, 0.10, 140, 52, 0.02, 0.05), 0.0, 0.75)
            buf:Mix(T.Chirp(rate, 0.08, f, f * 0.48):Decay(0.04), 0.005, 0.70)
            buf:Mix(T.Burst(rate, ctx.rng, 0.045, 0.02, { bandpass = 2400 }), 0.0, 0.45)
            return buf
        end,
    })

    SoundSynth.Define("wb_alert", {
        sampleRate = 24000, variants = 2, peak = 0.55,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.26)
            buf:Mix(T.Chirp(rate, 0.09, 520, 390), 0.0, 0.7)
            buf:Mix(T.Chirp(rate, 0.11, 460, 310), 0.11, 0.8)
            return buf
        end,
    })

    SoundSynth.Define("wb_eat", {
        sampleRate = 24000, variants = 2, peak = 0.50,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.18)
            buf:Mix(T.Burst(rate, ctx.rng, 0.05, 0.025, { bandpass = 1100 }), 0.0, 0.6)
            buf:Mix(T.Chirp(rate, 0.07, 420, 680), 0.05, 0.55)
            return buf
        end,
    })

    SoundSynth.Define("wb_phone", {
        sampleRate = 24000, variants = 1, peak = 0.55,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.38)
            buf:Mix(T.Bell(rate, T.Hz(76), 0.14), 0.0, 0.65)
            buf:Mix(T.Bell(rate, T.Hz(81), 0.16), 0.14, 0.75)
            return buf
        end,
    })

    SoundSynth.Define("wb_upgrade", {
        sampleRate = 24000, variants = 2, peak = 0.65,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.36)
            buf:Mix(T.Chirp(rate, 0.14, 340, 680), 0.0, 0.6)
            buf:Mix(T.Bell(rate, T.Hz(79), 0.22), 0.12, 0.75)
            return buf
        end,
    })

    SoundSynth.Define("wb_scratch", {
        sampleRate = 24000, variants = 3, peak = 0.42,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.065)
            local fBand = 2400 + ctx.variant * 420
            buf:Mix(T.Burst(rate, ctx.rng, 0.055, 0.022, { bandpass = fBand }), 0.0, 0.72)
            buf:Mix(T.Chirp(rate, 0.04, 1800, 2600):Decay(0.018), 0.005, 0.28)
            return buf
        end,
    })

    SoundSynth.Define("wb_reel_tick", {
        sampleRate = 24000, variants = 3, peak = 0.38,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local f = 1320 + ctx.variant * 140
            return T.Chirp(rate, 0.028, f, f * 0.72):Decay(0.014)
        end,
    })

    SoundSynth.Define("wb_reel_lock", {
        sampleRate = 24000, variants = 2, peak = 0.68,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 0.22)
            local n = 79 + ctx.variant * 2
            buf:Mix(T.Bell(rate, T.Hz(n), 0.16), 0.0, 0.80)
            buf:Mix(T.Bell(rate, T.Hz(n + 12), 0.14), 0.02, 0.45)
            return buf
        end,
    })

    SoundSynth.Define("wb_grand_bell", {
        sampleRate = 24000, variants = 1, peak = 0.90,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local buf = AudioBuffer(rate, 1.05)
            for i, note in ipairs({ 60, 64, 67, 72, 76, 79, 84 }) do
                buf:Mix(T.Bell(rate, T.Hz(note), 0.42), (i - 1) * 0.065, 0.72)
            end
            buf:Mix(T.Bell(rate, T.Hz(96), 0.55), 0.45, 0.65)
            return buf
        end,
    })

    SoundSynth.Define("wb_bgm_night", {
        sampleRate = 22050, variants = 1, peak = 0.24, loop = true,
        build = function(ctx)
            local T = ctx.toolbox
            local rate = ctx.sampleRate
            local beat = 0.75 -- 80 BPM Chill Lo-Fi
            local sec = beat * 16 -- 12.0s 4小节循环
            local buf = AudioBuffer(rate, sec + 0.35)

            local function rhodesNote(freq, dur)
                local b = AudioBuffer(rate, dur)
                b:AddOscillator(WAVE_SINE, freq, 0, 1.0)
                b:AddOscillator(WAVE_SINE, freq * 2.0, 0, 0.20)
                b:AddOscillator(WAVE_SINE, freq * 3.0, 0, 0.05)
                return b:Decay(dur * 0.48, 0.012):Fade(0.01, 0.08)
            end

            local function bassNote(freq, dur)
                return AudioBuffer(rate, dur)
                    :AddOscillator(WAVE_SINE, freq, 0, 1.0)
                    :Decay(dur * 0.55, 0.015)
                    :Fade(0.01, 0.06)
            end

            -- 4小节 Lo-Fi 和弦进行：Am7 -> Fmaj7 -> Dm7 -> Em7
            local bars = {
                { bass = 45, chord = { 57, 60, 64, 67 } },
                { bass = 41, chord = { 53, 57, 60, 64 } },
                { bass = 38, chord = { 50, 53, 57, 60 } },
                { bass = 40, chord = { 52, 55, 59, 62 } },
            }
            for bi, bar in ipairs(bars) do
                local t0 = (bi - 1) * 4 * beat
                for ni, midi in ipairs(bar.chord) do
                    local keyBuf = rhodesNote(T.Hz(midi), 2.1)
                    buf:Mix(keyBuf, t0 + (ni - 1) * 0.025, 0.22, true)
                    local softRevoice = rhodesNote(T.Hz(midi), 1.3)
                    buf:Mix(softRevoice, t0 + 2.5 * beat + (ni - 1) * 0.02, 0.12, true)
                end
                buf:Mix(bassNote(T.Hz(bar.bass), 1.35), t0, 0.32, true)
                buf:Mix(bassNote(T.Hz(bar.bass), 1.05), t0 + 2.0 * beat, 0.24, true)
            end
            coroutine.yield()

            -- 细腻治愈的五声音阶电钢主旋律（带呼吸留白）
            local melody = {
                { 0.5, 76, 1.1 }, { 2.0, 74, 0.9 }, { 3.0, 72, 1.1 },
                { 4.5, 69, 1.2 }, { 6.0, 72, 0.9 }, { 7.0, 74, 1.0 },
                { 8.5, 76, 1.1 }, { 10.0, 79, 1.0 }, { 11.0, 76, 0.9 },
                { 12.5, 74, 1.0 }, { 14.0, 72, 1.1 }, { 15.0, 69, 1.4 },
            }
            for _, m in ipairs(melody) do
                local bell = T.Bell(rate, T.Hz(m[2]), m[3])
                buf:Mix(bell, m[1] * beat, 0.18, true)
            end
            coroutine.yield()

            -- 轻柔低频 Lo-Fi 律动（底鼓+轻刷拍）
            local kick = T.Thump(rate, 0.16, 86, 40, 0.032, 0.08)
            for bi = 0, 3 do
                local t0 = bi * 4 * beat
                buf:Mix(kick, t0, 0.22, true)
                buf:Mix(kick, t0 + 2.0 * beat, 0.18, true)
                local hat1 = T.Burst(rate, ctx.rng, 0.030, 0.010, { highpass = 4800, lowpass = 8500 })
                local hat2 = T.Burst(rate, ctx.rng, 0.030, 0.010, { highpass = 4800, lowpass = 8500 })
                buf:Mix(hat1, t0 + 1.0 * beat, 0.055, true)
                buf:Mix(hat2, t0 + 3.0 * beat, 0.055, true)
            end

            buf:Biquad(BIQUAD_LOWPASS, 2600, 0.707)
            buf:SoftClip(1.25)
            return buf:LoopCrossfade(sec, true)
        end,
    })
end

local function ensureDeviceAwake(fromGesture)
    if fromGesture then
        paused_ = false
        gestureAwake_ = true
    end
    if not audio then return end

    pcall(function()
        if audio.IsInitialized and not audio:IsInitialized() and audio.SetMode then
            audio:SetMode(100, 44100, true, true)
        end
    end)

    pcall(function()
        if audio.SetMasterGain then
            audio:SetMasterGain(SOUND_MASTER or "Master", 1.0)
            audio:SetMasterGain(SOUND_MUSIC or "Music", 1.0)
            audio:SetMasterGain("Dry", 1.0)
            audio:SetMasterGain("Ambient", 1.0)
        end
    end)

    pcall(function()
        local needPlay = fromGesture or (audio.IsPlaying and not audio:IsPlaying())
        if needPlay and audio.Play then
            audio:Play()
        end
    end)

    if fromGesture or (not paused_) then
        pcall(function()
            if audio.ResumeAll then audio:ResumeAll() end
        end)
        pcall(function()
            if audio.ResumeSoundType then
                audio:ResumeSoundType("Dry")
                audio:ResumeSoundType("Ambient")
                audio:ResumeSoundType(SOUND_MUSIC or "Music")
            end
        end)
    end
end

local function buildFallbackPcmSound(rate, durSec, fn, looped)
    if not VectorBuffer or not Sound then return nil end
    local ok, snd = pcall(function()
        local frames = math.max(64, math.floor(rate * durSec + 0.5))
        local vb = VectorBuffer()
        local twoPi = math.pi * 2
        for i = 0, frames - 1 do
            local t = i / rate
            local sVal = fn(t, durSec, twoPi) or 0
            if sVal > 1 then sVal = 1 elseif sVal < -1 then sVal = -1 end
            vb:WriteShort(math.floor(sVal * 32760 + 0.5))
        end
        vb:Seek(0)
        local sObj = Sound.new()
        sObj:SetFormat(rate, true, false)
        sObj:LoadRaw(vb)
        if looped and sObj.SetLooped then sObj:SetLooped(true) end
        return sObj
    end)
    return ok and snd or nil
end

local function buildFallbackSfxBank()
    if fallbackSounds_.wb_click then return end
    local rate = 24000
    fallbackSounds_.wb_click = buildFallbackPcmSound(rate, 0.045, function(t, dur, twoPi)
        local env = math.exp(-t / 0.014) * math.min(1, t / 0.002)
        local f = 960 + 260 * (t / dur)
        return math.sin(twoPi * f * t) * 0.45 * env
    end)
    fallbackSounds_.wb_cash = buildFallbackPcmSound(rate, 0.22, function(t, _, twoPi)
        local f = (t < 0.065) and 1174 or 1568
        local tl = (t < 0.065) and t or (t - 0.065)
        local env = math.exp(-tl / 0.055) * math.min(1, tl / 0.002)
        return (math.sin(twoPi * f * t) + 0.28 * math.sin(twoPi * f * 2 * t)) * 0.52 * env
    end)
    fallbackSounds_.wb_bigdrop = buildFallbackPcmSound(rate, 0.42, function(t, _, twoPi)
        local idx = math.min(4, math.floor(t / 0.075) + 1)
        local notes = { 523.25, 659.25, 783.99, 1046.5 }
        local tl = t - (idx - 1) * 0.075
        local env = math.exp(-tl / 0.095) * math.min(1, tl / 0.003)
        return math.sin(twoPi * notes[idx] * t) * 0.62 * env
    end)
    fallbackSounds_.wb_mythic = buildFallbackPcmSound(rate, 0.72, function(t, _, twoPi)
        local idx = math.min(6, math.floor(t / 0.072) + 1)
        local notes = { 523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98 }
        local tl = t - (idx - 1) * 0.072
        local env = math.exp(-tl / 0.13) * math.min(1, tl / 0.003)
        return (math.sin(twoPi * notes[idx] * t) + 0.35 * math.sin(twoPi * notes[idx] * 2 * t)) * 0.68 * env
    end)
    fallbackSounds_.wb_crit = buildFallbackPcmSound(rate, 0.20, function(t, dur, twoPi)
        local env = math.exp(-t / 0.06) * math.min(1, t / 0.002)
        local f = 820 - 480 * (t / dur)
        return (math.sin(twoPi * f * t) * 0.65 + math.sin(twoPi * 110 * t) * 0.45) * 0.68 * env
    end)
    fallbackSounds_.wb_alert = buildFallbackPcmSound(rate, 0.24, function(t, _, twoPi)
        local f = (t < 0.11) and (520 - 1100 * t) or (460 - 1100 * (t - 0.11))
        local tl = (t < 0.11) and t or (t - 0.11)
        local env = math.exp(-tl / 0.055) * math.min(1, tl / 0.003)
        return math.sin(twoPi * f * t) * 0.50 * env
    end)
    fallbackSounds_.wb_eat = buildFallbackPcmSound(rate, 0.15, function(t, dur, twoPi)
        local env = math.exp(-t / 0.045) * math.min(1, t / 0.003)
        return math.sin(twoPi * (420 + 240 * (t / dur)) * t) * 0.45 * env
    end)
    fallbackSounds_.wb_phone = buildFallbackPcmSound(rate, 0.32, function(t, _, twoPi)
        local f = (t < 0.14) and 1318 or 1760
        local tl = (t < 0.14) and t or (t - 0.14)
        local env = math.exp(-tl / 0.065) * math.min(1, tl / 0.003)
        return math.sin(twoPi * f * t) * 0.50 * env
    end)
    fallbackSounds_.wb_upgrade = buildFallbackPcmSound(rate, 0.30, function(t, dur, twoPi)
        local env = math.exp(-t / 0.10) * math.min(1, t / 0.003)
        local f = 440 + 440 * (t / dur)
        return math.sin(twoPi * f * t) * 0.55 * env
    end)
    fallbackSounds_.wb_scratch = buildFallbackPcmSound(rate, 0.055, function(t, dur, twoPi)
        local env = math.exp(-t / 0.020) * math.min(1, t / 0.002)
        local grain = math.sin(twoPi * 2400 * t) * 0.5 + math.sin(twoPi * 3710 * t) * 0.5
        return grain * 0.35 * env
    end)
    fallbackSounds_.wb_reel_tick = buildFallbackPcmSound(rate, 0.030, function(t, _, twoPi)
        local env = math.exp(-t / 0.010)
        return math.sin(twoPi * 1380 * t) * 0.38 * env
    end)
    fallbackSounds_.wb_reel_lock = buildFallbackPcmSound(rate, 0.20, function(t, _, twoPi)
        local env = math.exp(-t / 0.065) * math.min(1, t / 0.002)
        return (math.sin(twoPi * 1046.5 * t) * 0.7 + math.sin(twoPi * 1568 * t) * 0.4) * 0.55 * env
    end)
    fallbackSounds_.wb_grand_bell = buildFallbackPcmSound(rate, 0.85, function(t, _, twoPi)
        local idx = math.min(6, math.floor(t / 0.075) + 1)
        local notes = { 523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98 }
        local f = notes[idx]
        local tl = t - (idx - 1) * 0.075
        local env = math.exp(-math.max(0, tl) / 0.16)
        return (math.sin(twoPi * f * t) + 0.35 * math.sin(twoPi * f * 2 * t)) * 0.60 * env
    end)
    fallbackSounds_.wb_riser = buildFallbackPcmSound(rate, 0.85, function(t, _, twoPi)
        local f = 220 + (t / 0.85) * 660
        local env = math.min(1, t / 0.04) * math.exp(-math.max(0, t - 0.55) / 0.25)
        return math.sin(twoPi * f * t) * 0.45 * env
    end)
    -- 轻柔 4 秒 Lo-Fi 兜底和弦循环（零外部依赖，直到 MP3 或 SoundPlayer 接管）
    fallbackSounds_.wb_bgm_night = buildFallbackPcmSound(11025, 4.0, function(t, dur, twoPi)
        local bar = math.floor(t / 1.0) % 4
        local roots = { 220.0, 174.61, 146.83, 164.81 }
        local thirds = { 261.63, 220.0, 174.61, 196.0 }
        local tl = t % 1.0
        local env = math.exp(-tl / 0.62) * math.min(1, tl / 0.025)
        local loopFade = math.min(1, t / 0.03) * math.min(1, (dur - t) / 0.03)
        local sig = math.sin(twoPi * roots[bar + 1] * t) * 0.45 + math.sin(twoPi * thirds[bar + 1] * t) * 0.35
        return sig * 0.24 * env * loopFade
    end, true)

    if audioScene_ and #fallbackVoices_ == 0 then
        for i = 1, 6 do
            local n = audioScene_:CreateChild("FbSfx" .. i)
            local src = n:CreateComponent("SoundSource")
            src:SetSoundType("Dry")
            fallbackVoices_[i] = src
        end
        local bn = audioScene_:CreateChild("FbBgmNode")
        local bsrc = bn:CreateComponent("SoundSource")
        bsrc:SetSoundType("Ambient")
        fallbackBgmSrc_ = bsrc
    end
end

local function refreshBgm(forceRestart)
    if not inited_ then return end
    local wantBgm = unlocked_ and (not paused_) and (prefsRef.bgmOn == true)

    if bgmAssetReady_ and bgmSource_ and bgmSound_ then
        if bgmLoop_ then
            pcall(function() bgmLoop_:Stop(0.25) end)
            bgmLoop_ = nil
        end
        if fallbackBgmSrc_ then
            pcall(function() fallbackBgmSrc_:Stop() end)
        end
        if wantBgm then
            pcall(function()
                if bgmSound_.SetLooped then bgmSound_:SetLooped(true) end
                if forceRestart or not bgmSource_:IsPlaying() then
                    bgmSource_:Play(bgmSound_, 0, 0.38)
                else
                    bgmSource_:SetGain(0.38)
                end
            end)
        else
            pcall(function() bgmSource_:Stop() end)
        end
        return
    end

    if soundPlayerReady_ and SoundPlayer then
        if fallbackBgmSrc_ then
            pcall(function() fallbackBgmSrc_:Stop() end)
        end
        if wantBgm then
            local needNew = forceRestart or (not bgmLoop_)
            if not needNew and bgmLoop_ and bgmLoop_.IsAlive then
                local okAlive, alive = pcall(function() return bgmLoop_:IsAlive() end)
                if okAlive and not alive then needNew = true end
            end
            if needNew then
                if bgmLoop_ then
                    pcall(function() bgmLoop_:Stop(0.05) end)
                    bgmLoop_ = nil
                end
                pcall(function()
                    bgmLoop_ = SoundPlayer.Loop("wb_bgm_night", { gain = 0.38 })
                end)
            else
                pcall(function() bgmLoop_:SetGain(0.38) end)
            end
        else
            if bgmLoop_ then
                pcall(function() bgmLoop_:Stop(0.05) end)
                bgmLoop_ = nil
            end
        end
        return
    end

    if fallbackBgmSrc_ and fallbackSounds_.wb_bgm_night then
        if wantBgm then
            pcall(function()
                if forceRestart or not fallbackBgmSrc_:IsPlaying() then
                    fallbackBgmSrc_:Play(fallbackSounds_.wb_bgm_night, 0, 0.34)
                else
                    fallbackBgmSrc_:SetGain(0.34)
                end
            end)
        else
            pcall(function() fallbackBgmSrc_:Stop() end)
        end
    end
end

local function loadSfxAsset(key)
    local spec = SFX_MANIFEST[key]
    if not spec or not cache or not inited_ then return end
    if sfxAssetSounds_[key] or sfxAssetLoading_[key] then return end
    local function onLoaded(snd)
        sfxAssetLoading_[key] = nil
        if not snd or not inited_ then return end
        local sz = (snd.GetDataSize and snd:GetDataSize()) or 0
        local len = (snd.GetLength and snd:GetLength()) or 0
        if sz > 0 or len > 0.02 then
            sfxAssetSounds_[key] = snd
        end
    end
    if cache.GetResourceAsync then
        sfxAssetLoading_[key] = true
        local ok = pcall(function()
            cache:GetResourceAsync("Sound", spec.path, onLoaded)
        end)
        if not ok then
            sfxAssetLoading_[key] = nil
        end
    elseif cache.GetResource then
        local ok, snd = pcall(function()
            return cache:GetResource("Sound", spec.path)
        end)
        if ok and snd then onLoaded(snd) end
    end
end

local function preloadAllSfxAssets()
    if not cache or not inited_ then return end
    for key in pairs(SFX_MANIFEST) do
        loadSfxAsset(key)
    end
end

local function bindBgmSound(snd)
    if not snd or not audioScene_ or not inited_ then return false end
    local sz = (snd.GetDataSize and snd:GetDataSize()) or 0
    local len = (snd.GetLength and snd:GetLength()) or 0
    if sz <= 0 and len <= 0.5 then return false end
    local ok = pcall(function()
        if snd.SetLooped then snd:SetLooped(true) end
        if not bgmSource_ then
            local bgmNode = audioScene_:CreateChild("BgmMusicNode")
            local src = bgmNode:CreateComponent("SoundSource")
            src:SetSoundType(SOUND_MUSIC or "Music")
            bgmSource_ = src
        end
        bgmSound_ = snd
        bgmAssetReady_ = true
    end)
    if ok and bgmAssetReady_ then
        refreshBgm(true)
        return true
    end
    return false
end

function AudioService.Init(prefs)
    if prefs then prefsRef = prefs end
    if inited_ then return end
    if not audio or not Scene then return end

    local okCore, errCore = pcall(function()
        ensureDeviceAwake(false)
        audioScene_ = Scene()
        local cam = audioScene_:CreateChild("AudioListenerNode")
        local listener = cam:CreateComponent("SoundListener")
        audio:SetListener(listener)
        inited_ = true
    end)
    if not okCore then
        print("[AudioService] core init skipped: " .. tostring(errCore))
        return
    end

    -- 尝试加载 urhox-libs SoundPlayer/SoundSynth（部分运行环境若缺少 RandomGenerator 则自动走纯 PCM 兜底）
    soundPlayerReady_ = false
    if tryLoadLibs() then
        local okSp, errSp = pcall(function()
            defineSounds()
            SoundPlayer.Init({ scene = audioScene_, voices = { Dry = 8, Ambient = 4 } })
            SoundPlayer.Register("wb_click",     { bus = "Dry", max = 3, priority = 2, gain = 0.55 })
            SoundPlayer.Register("wb_cash",      { bus = "Dry", max = 3, priority = 5, gain = 0.75 })
            SoundPlayer.Register("wb_bigdrop",   { bus = "Dry", max = 2, priority = 8, gain = 0.85 })
            SoundPlayer.Register("wb_mythic",    { bus = "Dry", max = 2, priority = 9, gain = 0.92 })
            SoundPlayer.Register("wb_riser",     { bus = "Dry", max = 2, priority = 6, gain = 0.72 })
            SoundPlayer.Register("wb_crit",      { bus = "Dry", max = 3, priority = 7, gain = 0.80 })
            SoundPlayer.Register("wb_alert",     { bus = "Dry", max = 2, priority = 6, gain = 0.65 })
            SoundPlayer.Register("wb_eat",       { bus = "Dry", max = 2, priority = 4, gain = 0.60 })
            SoundPlayer.Register("wb_phone",     { bus = "Dry", max = 2, priority = 7, gain = 0.70 })
            SoundPlayer.Register("wb_upgrade",   { bus = "Dry", max = 2, priority = 7, gain = 0.75 })
            SoundPlayer.Register("wb_scratch",   { bus = "Dry", max = 3, priority = 3, gain = 0.45 })
            SoundPlayer.Register("wb_reel_tick", { bus = "Dry", max = 3, priority = 3, gain = 0.42 })
            SoundPlayer.Register("wb_reel_lock", { bus = "Dry", max = 2, priority = 7, gain = 0.72 })
            SoundPlayer.Register("wb_grand_bell",   { bus = "Dry", max = 1, priority = 10, gain = 0.92 })
            SoundPlayer.Register("wb_bgm_night", { bus = "Ambient", gain = 0.38 })
            SoundSynth.Prepare({
                "wb_click", "wb_cash", "wb_eat", "wb_alert", "wb_phone", "wb_upgrade",
                "wb_bigdrop", "wb_mythic", "wb_riser", "wb_crit", "wb_scratch", "wb_reel_tick", "wb_reel_lock",
                "wb_grand_bell", "wb_bgm_night",
            })
        end)
        if okSp then
            soundPlayerReady_ = true
        else
            print("[AudioService] SoundPlayer fallback to PCM bank: " .. tostring(errSp))
            pcall(buildFallbackSfxBank)
        end
    else
        pcall(buildFallbackSfxBank)
    end

    -- 为 34 条真实采样 .wav 创建 10 声道并发播放池，并异步预加载
    if audioScene_ and #sfxAssetVoices_ == 0 then
        for i = 1, 10 do
            local n = audioScene_:CreateChild("SfxWavVoice" .. i)
            local src = n:CreateComponent("SoundSource")
            src:SetSoundType("Dry")
            sfxAssetVoices_[i] = src
        end
        sfxAssetCursor_ = 1
    end
    preloadAllSfxAssets()

    -- 异步加载成品 MP3（移动端 DWP 下载就绪后再平滑接管 BGM）
    if cache then
        if cache.GetResourceAsync then
            pcall(function()
                cache:GetResourceAsync("Sound", BGM_ASSET_PATH, function(snd)
                    bindBgmSound(snd)
                end)
            end)
        elseif cache.GetResource then
            pcall(function()
                local snd = cache:GetResource("Sound", BGM_ASSET_PATH)
                bindBgmSound(snd)
            end)
        end
    end

    -- 独立事件接收器：任何真实触摸/点击立即唤醒移动端 AudioContext，应用切前后台同步恢复
    if Node then
        pcall(function()
            audioEventNode_ = Node()
            audioEventSO_ = audioEventNode_:CreateScriptObject("LuaScriptObject")
            if audioEventSO_ and audioEventSO_.SubscribeToEvent then
                local onGesture = function() AudioService.OnUserGesture() end
                local onBg = function() AudioService.SetPaused(true) end
                local onFg = function()
                    AudioService.SetPaused(false)
                    AudioService.OnUserGesture()
                end
                audioEventSO_:SubscribeToEvent("TouchBegin", onGesture)
                audioEventSO_:SubscribeToEvent("TouchEnd", onGesture)
                audioEventSO_:SubscribeToEvent("MouseButtonDown", onGesture)
                audioEventSO_:SubscribeToEvent("AppWillEnterBackground", onBg)
                audioEventSO_:SubscribeToEvent("AppDidEnterBackground", onBg)
                audioEventSO_:SubscribeToEvent("AppWillEnterForeground", onFg)
                audioEventSO_:SubscribeToEvent("AppDidEnterForeground", onFg)
            end
        end)
    end

    local isInit = audio.IsInitialized and audio:IsInitialized() or false
    local isPlay = audio.IsPlaying and audio:IsPlaying() or false
    local rate = audio.GetMixRate and audio:GetMixRate() or 0
    print(string.format("[AudioService] init ok: sp=%s init=%s play=%s rate=%d",
        tostring(soundPlayerReady_), tostring(isInit), tostring(isPlay), tonumber(rate) or 0))
end

function AudioService.Update(dt)
    local step = math.min(math.max(dt or 0, 0), 0.05)
    nowTime_ = nowTime_ + step
    if not inited_ or not unlocked_ or paused_ or not prefsRef.bgmOn then
        return
    end
    watchdogAccum_ = watchdogAccum_ + step
    if watchdogAccum_ >= 1.0 then
        watchdogAccum_ = 0
        if audio and audio.IsPlaying and not audio:IsPlaying() then
            ensureDeviceAwake(false)
        end
        if bgmAssetReady_ and bgmSource_ and bgmSound_ then
            pcall(function()
                if not bgmSource_:IsPlaying() then
                    bgmSource_:Play(bgmSound_, 0, 0.38)
                end
            end)
        elseif soundPlayerReady_ and not bgmLoop_ then
            refreshBgm(false)
        elseif (not soundPlayerReady_) and fallbackBgmSrc_ then
            pcall(function()
                if not fallbackBgmSrc_:IsPlaying() then
                    refreshBgm(true)
                end
            end)
        end
    end
end

function AudioService.OnUserGesture()
    if not inited_ then return end
    ensureDeviceAwake(true)
    unlocked_ = true
    local needRestart = bgmAssetReady_ and bgmSource_ and (prefsRef.bgmOn == true) and (not paused_)
    if needRestart then
        local okPlay, playing = pcall(function() return bgmSource_:IsPlaying() end)
        refreshBgm(not (okPlay and playing))
    else
        refreshBgm(false)
    end
end

function AudioService.Unlock()
    if not inited_ then return end
    ensureDeviceAwake(false)
    unlocked_ = true
    refreshBgm(false)
end

function AudioService.ApplyPrefs(prefs)
    if prefs then prefsRef = prefs end
    if unlocked_ and not paused_ then
        ensureDeviceAwake(false)
    end
    refreshBgm(false)
end

function AudioService.SetPaused(paused)
    paused_ = (paused == true)
    if not audio then return end
    if paused_ then
        pcall(function()
            audio:PauseSoundType("Dry")
            audio:PauseSoundType("Ambient")
            audio:PauseSoundType(SOUND_MUSIC or "Music")
        end)
    else
        pcall(function() if audio.ResumeAll then audio:ResumeAll() end end)
        pcall(function()
            audio:ResumeSoundType("Dry")
            audio:ResumeSoundType("Ambient")
            audio:ResumeSoundType(SOUND_MUSIC or "Music")
        end)
        pcall(function() if audio.Play then audio:Play() end end)
    end
    refreshBgm(false)
end

function AudioService.Play(name, gainMul, pitchMul)
    if not inited_ or paused_ then return end
    ensureDeviceAwake(false)
    unlocked_ = true
    refreshBgm(false)
    if not prefsRef.sfxOn then return end
    local spec = SFX_MANIFEST[name]
    local cd = (spec and spec.cd) or 0.05
    local last = lastPlay_[name] or -1
    if nowTime_ - last < cd then return end
    lastPlay_[name] = nowTime_

    local wavSnd = sfxAssetSounds_[name]
    if wavSnd and #sfxAssetVoices_ > 0 then
        local okWav = pcall(function()
            local src = sfxAssetVoices_[sfxAssetCursor_]
            sfxAssetCursor_ = (sfxAssetCursor_ % #sfxAssetVoices_) + 1
            if not src then error("no voice") end
            local j = (spec and spec.jitter) or 0
            local jDelta = (j > 0) and ((math.random() * 2 - 1) * j) or 0
            local pitch = math.max(0.75, math.min(1.45, (pitchMul or 1.0) * (1.0 + jDelta)))
            local baseFreq = (wavSnd.GetFrequency and wavSnd:GetFrequency()) or 22050
            if baseFreq <= 0 then baseFreq = 22050 end
            -- 复用 SoundSource 必须显式传入目标采样率，防止沿用上一声道的频率
            local playFreq = math.max(8000, math.floor(baseFreq * pitch + 0.5))
            local gain = math.min(1.0, math.max(0.0, ((spec and spec.gain) or 0.78) * (gainMul or 1.0)))
            src:Play(wavSnd, playFreq, gain)
        end)
        if okWav then return end
    elseif spec then
        loadSfxAsset(name)
    end

    local fbName = (spec and spec.fallback) or name
    if soundPlayerReady_ and SoundPlayer then
        pcall(function()
            SoundPlayer.Play(fbName, { gain = gainMul or 1 })
        end)
    else
        local snd = fallbackSounds_[fbName]
        if snd and #fallbackVoices_ > 0 then
            pcall(function()
                local src = fallbackVoices_[fallbackVoiceCursor_]
                fallbackVoiceCursor_ = (fallbackVoiceCursor_ % #fallbackVoices_) + 1
                if src then
                    local baseFreq = (snd.GetFrequency and snd:GetFrequency()) or 24000
                    if baseFreq <= 0 then baseFreq = 24000 end
                    local pitch = math.max(0.75, math.min(1.45, pitchMul or 1.0))
                    src:Play(snd, math.floor(baseFreq * pitch + 0.5), 0.65 * (gainMul or 1))
                end
            end)
        end
    end
end

function AudioService.GetSfxManifest()
    return SFX_MANIFEST
end

function AudioService.Vibrate(kind)
    if not prefsRef.vibrateOn then return end
    if not sdk then return end
    pcall(function()
        if kind == "long" and sdk.VibrateLong then
            sdk:VibrateLong()
        elseif sdk.VibrateShort then
            sdk:VibrateShort(kind or "light")
        end
    end)
end

function AudioService.GetDebugStatus()
    return {
        inited = inited_,
        unlocked = unlocked_,
        paused = paused_,
        gestureAwake = gestureAwake_,
        bgmAssetReady = bgmAssetReady_,
    }
end

function AudioService.Shutdown()
    if audioEventSO_ and audioEventSO_.UnsubscribeFromAllEvents then
        pcall(function() audioEventSO_:UnsubscribeFromAllEvents() end)
    end
    audioEventSO_ = nil
    audioEventNode_ = nil
    if bgmSource_ then
        pcall(function() bgmSource_:StopImmediate() end)
    end
    bgmSource_ = nil
    bgmSound_ = nil
    if fallbackBgmSrc_ then
        pcall(function() fallbackBgmSrc_:StopImmediate() end)
    end
    fallbackBgmSrc_ = nil
    for _, v in ipairs(fallbackVoices_) do
        pcall(function() v:StopImmediate() end)
    end
    fallbackVoices_ = {}
    fallbackSounds_ = {}
    for _, v in ipairs(sfxAssetVoices_) do
        pcall(function() v:StopImmediate() end)
    end
    sfxAssetVoices_ = {}
    sfxAssetSounds_ = {}
    sfxAssetLoading_ = {}
    sfxAssetCursor_ = 1
    if inited_ and soundPlayerReady_ and SoundPlayer then
        pcall(function()
            SoundPlayer.StopAll(0.1)
            SoundPlayer.Shutdown()
        end)
    end
    soundPlayerReady_ = false
    bgmLoop_ = nil
    rainLoop_ = nil
    audioScene_ = nil
    inited_ = false
    unlocked_ = false
    paused_ = false
    gestureAwake_ = false
    bgmAssetReady_ = false
    watchdogAccum_ = 0
end

return AudioService

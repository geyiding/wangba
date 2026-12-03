-- ============================================================================
-- AudioService: 程序化音效与深夜网吧氛围 BGM（SoundSynth + SoundPlayer）
--   * 50ms SFX 节流防叠音爆音；首次手势交互后解锁；音乐/音效/振动独立开关
-- ============================================================================
local AudioService = {}

local BGM_ASSET_PATH = "audio/Late_Night_Netcafe_Lo-Fi_20261203064533.mp3"

local defined_ = false
local inited_ = false
local unlocked_ = false
local bgmLoop_ = nil
local bgmSource_ = nil
local bgmSound_ = nil
local rainLoop_ = nil
local audioScene_ = nil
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

function AudioService.Init(prefs)
    if prefs then prefsRef = prefs end
    if inited_ then return end
    if not audio or not Scene then return end
    if not tryLoadLibs() then return end

    local ok, err = pcall(function()
        defineSounds()
        audioScene_ = Scene()
        local cam = audioScene_:CreateChild("AudioListenerNode")
        local listener = cam:CreateComponent("SoundListener")
        audio:SetListener(listener)

        -- 优先尝试加载生成的真 Lo-Fi 成品 MP3，并用已修复的程序化 12s Lo-Fi 兜底
        if cache then
            pcall(function()
                local snd = cache:GetResource("Sound", BGM_ASSET_PATH)
                if snd then
                    snd:SetLooped(true)
                    local bgmNode = audioScene_:CreateChild("BgmMusicNode")
                    local src = bgmNode:CreateComponent("SoundSource")
                    src:SetSoundType(SOUND_MUSIC or "Music")
                    bgmSound_ = snd
                    bgmSource_ = src
                end
            end)
        end

        SoundPlayer.Init({ scene = audioScene_, voices = { Dry = 8, Ambient = 4 } })
        SoundPlayer.Register("wb_click",    { bus = "Dry", max = 3, priority = 2, gain = 0.55 })
        SoundPlayer.Register("wb_cash",     { bus = "Dry", max = 3, priority = 5, gain = 0.75 })
        SoundPlayer.Register("wb_bigdrop",  { bus = "Dry", max = 2, priority = 8, gain = 0.85 })
        SoundPlayer.Register("wb_alert",    { bus = "Dry", max = 2, priority = 6, gain = 0.65 })
        SoundPlayer.Register("wb_eat",      { bus = "Dry", max = 2, priority = 4, gain = 0.60 })
        SoundPlayer.Register("wb_phone",    { bus = "Dry", max = 2, priority = 7, gain = 0.70 })
        SoundPlayer.Register("wb_upgrade",  { bus = "Dry", max = 2, priority = 7, gain = 0.75 })
        SoundPlayer.Register("wb_bgm_night",{ bus = "Ambient", gain = 0.42 })

        SoundSynth.Prepare({ "wb_click", "wb_cash", "wb_eat", "wb_alert", "wb_phone", "wb_upgrade", "wb_bigdrop", "wb_bgm_night" })
        inited_ = true
    end)
    if not ok then
        print("[AudioService] init skipped: " .. tostring(err))
    end
end

function AudioService.Update(dt)
    nowTime_ = nowTime_ + math.min(math.max(dt or 0, 0), 0.05)
end

local function refreshBgm()
    if not inited_ then return end
    if bgmSource_ and bgmSound_ then
        if unlocked_ and prefsRef.bgmOn then
            pcall(function()
                if not bgmSource_:IsPlaying() then
                    bgmSource_:Play(bgmSound_, 0, 0.38)
                else
                    bgmSource_:SetGain(0.38)
                end
            end)
        else
            pcall(function() bgmSource_:SetGain(0) end)
        end
        return
    end
    if not SoundPlayer then return end
    if unlocked_ and prefsRef.bgmOn then
        if not bgmLoop_ then
            pcall(function()
                bgmLoop_ = SoundPlayer.Loop("wb_bgm_night", { gain = 0.42 })
            end)
        else
            pcall(function() bgmLoop_:SetGain(0.42) end)
        end
    else
        if bgmLoop_ then
            pcall(function() bgmLoop_:SetGain(0) end)
        end
    end
end

function AudioService.Unlock()
    if unlocked_ then return end
    unlocked_ = true
    refreshBgm()
end

function AudioService.ApplyPrefs(prefs)
    if prefs then prefsRef = prefs end
    refreshBgm()
end

function AudioService.SetPaused(paused)
    if not audio then return end
    pcall(function()
        if paused then
            audio:PauseSoundType("Dry")
            audio:PauseSoundType("Ambient")
            audio:PauseSoundType(SOUND_MUSIC or "Music")
        else
            audio:ResumeSoundType("Dry")
            audio:ResumeSoundType("Ambient")
            audio:ResumeSoundType(SOUND_MUSIC or "Music")
        end
    end)
end

function AudioService.Play(name, gainMul)
    AudioService.Unlock()
    if not inited_ or not SoundPlayer or not prefsRef.sfxOn then return end
    local last = lastPlay_[name] or -1
    if nowTime_ - last < 0.05 then return end
    lastPlay_[name] = nowTime_
    pcall(function()
        SoundPlayer.Play(name, { gain = gainMul or 1 })
    end)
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

function AudioService.Shutdown()
    if bgmSource_ then
        pcall(function() bgmSource_:StopImmediate() end)
    end
    bgmSource_ = nil
    bgmSound_ = nil
    if inited_ and SoundPlayer then
        pcall(function()
            SoundPlayer.StopAll(0.1)
            SoundPlayer.Shutdown()
        end)
    end
    bgmLoop_ = nil
    rainLoop_ = nil
    audioScene_ = nil
    inited_ = false
end

return AudioService

--!strict
-- Suoni della corsa: motore, partenza, click dei cambi marcia e record superato.
-- I suoni sono pochi e sempre gli stessi: dopo molte corse non se ne accumulano.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local Types = require(ReplicatedStorage.Shared.Types)

-- Sotto questo volume il motore non si sente più e si ferma.
local SILENT_VOLUME = 0.005

local raceGroup: SoundGroup
local engineSound: Sound
local gearSound: Sound
local burnedSound: Sound
local missSound: Sound
local hitSound: Sound
local perfectSound: Sound
local recordSound: Sound
local musicSound: Sound
local musicId: string? = nil
-- Volume e tono a cui il motore si avvicina un po' a ogni fotogramma.
local engineVolume = 0
local enginePitch = FeedbackConfig.IDLE_ENGINE_PITCH
-- Il timbro dell'auto in corsa, da CarConfig.
local carPitch = 1
local carSputter = 0
-- Secondi in cui l'accelerazione deve ancora sfumare; infinito se non deve.
local gearFadeSeconds = math.huge

local SoundController = {}

local function createSound(name: string, soundId: string, volume: number): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId
	sound.Volume = volume
	sound.SoundGroup = raceGroup
	sound.Parent = raceGroup
	return sound
end

local function playFrom(sound: Sound, startSeconds: number)
	sound:Play()
	sound.TimePosition = startSeconds
end

local function playClick(quality: Types.ClickQuality, pitch: number)
	if quality == "Miss" then
		playFrom(missSound, 0)
		return
	end
	hitSound.PlaybackSpeed = pitch
	playFrom(hitSound, 0)
	if quality == "Perfect" then
		perfectSound.PlaybackSpeed = pitch
		playFrom(perfectSound, 0)
	end
end

-- Il motore al minimo, in attesa del semaforo.
function SoundController.startEngine(car: Types.CarData)
	carPitch = car.enginePitch
	carSputter = car.engineSputter
	gearSound.PlaybackSpeed = FeedbackConfig.GEAR_PITCH * carPitch
	SoundController.setCharge(0)
	engineSound.Volume = 0
	engineSound.PlaybackSpeed = enginePitch * carPitch
	engineSound:Play()
end

-- Mentre si tiene premuto il motore sale; charge va da 0 a 1, dove si brucia.
function SoundController.setCharge(charge: number)
	engineVolume, enginePitch = FeedbackMath.getChargeEngine(charge)
end

-- L'auto parte davvero: solo ora si sente com'è riuscito il click.
function SoundController.playLaunch(quality: Types.ClickQuality)
	playClick(quality, 1)
end

-- rarity è quella che si aveva prima del click: la nuova la deve ancora dire il server.
function SoundController.playShift(quality: Types.ClickQuality, rarity: number)
	playClick(quality, FeedbackMath.getClickPitch(rarity))
end

-- Entra una marcia, anche la prima e anche da sola: il motore tace un attimo e riparte dal basso.
function SoundController.enterGear()
	engineVolume = FeedbackConfig.CRUISE_ENGINE_VOLUME
	SoundController.setRevs(0)
	engineSound.Volume = 0
	engineSound.PlaybackSpeed = enginePitch * carPitch
	if not engineSound.IsPlaying then
		engineSound:Play()
	end
	gearFadeSeconds = math.huge
	playFrom(gearSound, FeedbackConfig.GEAR_SKIP_SECONDS)
end

-- Dopo l'ultimo cambio: niente stacco, il motore continua da dov'era.
function SoundController.enterFinalGear()
	engineVolume = FeedbackConfig.FINAL_ENGINE_VOLUME
	gearFadeSeconds = FeedbackConfig.GEAR_FADE_SECONDS
end

-- Va chiamata a ogni fotogramma in marcia. revs va da 0 a 1.
function SoundController.setRevs(revs: number)
	enginePitch = FeedbackMath.getGearPitch(revs)
end

-- Come setRevs, ma dopo l'ultimo cambio.
function SoundController.setFinalRise(startRevs: number, rise: number)
	enginePitch = FeedbackMath.getFinalPitch(startRevs, rise)
end

function SoundController.playBurned()
	SoundController.stopEngine()
	playFrom(burnedSound, 0)
end

-- Fine tempo: il contatore dei metri scatta.
function SoundController.playFinish()
	playClick("Good", 1)
end

function SoundController.playRecord()
	playFrom(recordSound, 0)
end

local function fadeMusic(volume: number): Tween
	local tween = TweenService:Create(
		musicSound,
		TweenInfo.new(FeedbackConfig.MUSIC_FADE_SECONDS),
		{ Volume = volume }
	)
	tween:Play()
	return tween
end

-- La musica della zona; nil per il silenzio. Se è già quella continua senza ripartire.
function SoundController.setMusic(soundId: string?)
	if soundId == musicId then
		return
	end
	musicId = soundId
	if soundId then
		musicSound.SoundId = soundId
		musicSound.Volume = 0
		musicSound:Play()
		fadeMusic(FeedbackConfig.MUSIC_VOLUME)
		return
	end
	fadeMusic(0).Completed:Once(function(playbackState: Enum.PlaybackState)
		if playbackState == Enum.PlaybackState.Completed then
			musicSound:Stop()
		end
	end)
end

-- Si spegne in dissolvenza: ci pensa updateEngine.
function SoundController.stopEngine()
	engineVolume = 0
	gearSound:Stop()
end

local function updateEngine(frameSeconds: number)
	if gearSound.IsPlaying then
		gearFadeSeconds -= frameSeconds
		local secondsLeft = gearSound.TimeLength - gearSound.TimePosition
		gearSound.Volume = FeedbackMath.getGearVolume(math.min(secondsLeft, gearFadeSeconds))
		if gearFadeSeconds <= 0 then
			gearSound:Stop()
		end
	end
	if not engineSound.IsPlaying then
		return
	end
	local share = 1 - math.exp(-frameSeconds / FeedbackConfig.ENGINE_SMOOTH_SECONDS)
	engineSound.Volume += (engineVolume - engineSound.Volume) * share
	local targetPitch = enginePitch * carPitch * FeedbackMath.getSputter(carSputter, os.clock())
	engineSound.PlaybackSpeed += (targetPitch - engineSound.PlaybackSpeed) * share
	if engineVolume == 0 and engineSound.Volume < SILENT_VOLUME then
		engineSound:Stop()
	end
end

function SoundController.init()
	raceGroup = Instance.new("SoundGroup")
	raceGroup.Name = "Race"
	raceGroup.Volume = FeedbackConfig.MASTER_VOLUME
	raceGroup.Parent = SoundService

	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.LowGain = 0
	equalizer.MidGain = 0
	equalizer.HighGain = FeedbackConfig.HIGH_GAIN_DECIBELS
	equalizer.Parent = raceGroup

	engineSound = createSound("Engine", FeedbackConfig.ENGINE_SOUND_ID, 0)
	engineSound.Looped = true
	gearSound = createSound("Gear", FeedbackConfig.GEAR_SOUND_ID, FeedbackConfig.GEAR_VOLUME)
	gearSound.PlaybackSpeed = FeedbackConfig.GEAR_PITCH
	burnedSound =
		createSound("Burned", FeedbackConfig.BURNED_SOUND_ID, FeedbackConfig.BURNED_VOLUME)
	missSound = createSound("Miss", FeedbackConfig.MISS_SOUND_ID, FeedbackConfig.MISS_VOLUME)
	hitSound = createSound("Hit", FeedbackConfig.HIT_SOUND_ID, FeedbackConfig.HIT_VOLUME)
	perfectSound =
		createSound("Perfect", FeedbackConfig.PERFECT_SOUND_ID, FeedbackConfig.PERFECT_VOLUME)
	recordSound =
		createSound("Record", FeedbackConfig.RECORD_SOUND_ID, FeedbackConfig.RECORD_VOLUME)
	musicSound = createSound("Music", "", 0)
	musicSound.Looped = true
end

function SoundController.start()
	RunService.PreRender:Connect(updateEngine)
	-- Senza precaricarli il primo click sarebbe muto.
	ContentProvider:PreloadAsync({
		engineSound,
		gearSound,
		burnedSound,
		missSound,
		hitSound,
		perfectSound,
		recordSound,
	})
end

return SoundController

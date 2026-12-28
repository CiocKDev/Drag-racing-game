--!strict
-- Suoni della corsa: motore, cambio marcia e nota della rarità.
-- I suoni sono pochi e sempre gli stessi: dopo molte corse non se ne accumulano.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)

local engineSound: Sound
local shiftSound: Sound
local leadNoteSound: Sound
local noteSound: Sound
local isEngineOn = false
local engineCutUntil = 0
-- Quale nota è l'ultima chiesta: una più vecchia, ancora in attesa, non deve coprirla.
local lastNoteNumber = 0

local SoundController = {}

local function createSound(name: string, soundId: string, volume: number): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId
	sound.Volume = volume
	sound.Parent = SoundService
	return sound
end

local function playAt(sound: Sound, pitch: number)
	sound.PlaybackSpeed = pitch
	sound.TimePosition = 0
	sound:Play()
end

function SoundController.startEngine()
	isEngineOn = true
	engineSound.Volume = FeedbackConfig.ENGINE_VOLUME
	engineSound.PlaybackSpeed = FeedbackMath.getEnginePitch(0)
	if not engineSound.IsPlaying then
		engineSound:Play()
	end
end

-- Si spegne in dissolvenza: ci pensa fadeEngine.
function SoundController.stopEngine()
	isEngineOn = false
end

-- Va chiamata a ogni fotogramma della corsa. revs va da 0 a 1; a 1 il motore è sul limitatore.
function SoundController.setEngineRevs(revs: number)
	if not isEngineOn then
		return
	end
	local now = os.clock()
	local isCut = now < engineCutUntil
	if revs >= 1 then
		isCut = isCut or now * FeedbackConfig.LIMITER_CUTS_PER_SECOND % 1 < 0.5
	end
	engineSound.Volume = if isCut then 0 else FeedbackConfig.ENGINE_VOLUME
	engineSound.PlaybackSpeed = FeedbackMath.getEnginePitch(revs)
end

function SoundController.playShift(isHit: boolean)
	engineCutUntil = os.clock() + FeedbackConfig.SHIFT_CUT_SECONDS
	playAt(
		shiftSound,
		if isHit then FeedbackConfig.HIT_SHIFT_PITCH else FeedbackConfig.MISS_SHIFT_PITCH
	)
end

-- La nota della nuova rarità. fromRarity è nil per la partenza, che non ha una rarità precedente.
function SoundController.playRarity(rarity: number, fromRarity: number?)
	lastNoteNumber += 1
	local noteNumber = lastNoteNumber
	local pitch = FeedbackMath.getNotePitch(rarity)
	if not fromRarity then
		playAt(noteSound, pitch)
		return
	end
	playAt(leadNoteSound, FeedbackMath.getLeadPitch(fromRarity, rarity))
	task.delay(FeedbackConfig.NOTE_LEAD_SECONDS, function()
		if noteNumber == lastNoteNumber then
			playAt(noteSound, pitch)
		end
	end)
end

local function fadeEngine(frameSeconds: number)
	if isEngineOn or not engineSound.IsPlaying then
		return
	end
	engineSound.Volume -= FeedbackConfig.ENGINE_VOLUME * frameSeconds / FeedbackConfig.ENGINE_FADE_SECONDS
	if engineSound.Volume <= 0 then
		engineSound:Stop()
	end
end

function SoundController.init()
	engineSound =
		createSound("Engine", FeedbackConfig.ENGINE_SOUND_ID, FeedbackConfig.ENGINE_VOLUME)
	engineSound.Looped = true
	shiftSound = createSound("Shift", FeedbackConfig.SHIFT_SOUND_ID, FeedbackConfig.SHIFT_VOLUME)
	leadNoteSound =
		createSound("LeadNote", FeedbackConfig.NOTE_SOUND_ID, FeedbackConfig.NOTE_VOLUME / 2)
	noteSound = createSound("Note", FeedbackConfig.NOTE_SOUND_ID, FeedbackConfig.NOTE_VOLUME)
end

function SoundController.start()
	-- La dissolvenza continua anche quando la corsa non aggiorna più i fotogrammi.
	RunService.PreRender:Connect(fadeEngine)
	-- Senza precaricarli il primo click sarebbe muto.
	ContentProvider:PreloadAsync({ engineSound, shiftSound, noteSound })
end

return SoundController

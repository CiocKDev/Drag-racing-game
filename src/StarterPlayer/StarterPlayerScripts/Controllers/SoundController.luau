--!strict
-- Tutto ciò che si sente: motore, click, eventi fortunati e musica.
-- I suoni si creano una volta sola, all'avvio: dopo molte corse non se ne accumulano. Uno che non si carica
-- resta muto e il gioco continua.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local LuckConfig = require(ReplicatedStorage.Shared.LuckConfig)
local MusicFade = require(ReplicatedStorage.Shared.MusicFade)
local SoundConfig = require(ReplicatedStorage.Shared.SoundConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)

-- Sotto questo volume il motore non si sente più e si ferma.
local SILENT_VOLUME = 0.005

local effectsGroup: SoundGroup
local musicGroup: SoundGroup
-- Un motore per ogni voce di SoundConfig.ENGINES e un suono per ogni voce di EVENTS.
local engineSounds: { [string]: Sound } = {}
local eventSounds: { [string]: Sound } = {}
local engineSound: Sound
local gearSound: Sound
local burnedSound: Sound
local missSound: Sound
local hitSound: Sound
local perfectSound: Sound
local recordSound: Sound
local attractionSounds: { [string]: Sound } = {}
local musicFade = MusicFade.create()
-- Un Sound per ogni piatto di musicFade, e la musica che ha adesso.
local deckSounds: { Sound } = {}
local deckNames: { string? } = {}
local isInLobby = true
local zoneMusic: string? = nil
-- true mentre un evento molto raro la fa tacere.
local isMusicStopped = false
-- Secondi da quando è arrivata FINE DEL MONDO; nil se non c'è.
local worldEndSeconds: number? = nil
-- Il suono dell'evento di questa corsa e quanto se ne sente ancora: 1 finché non deve sfumare.
local eventSound: Sound? = nil
local eventVolume = 0
local eventShare = 1
local isEventFading = false
-- Volume e tono a cui il motore si avvicina un po' a ogni fotogramma.
local engineVolume = 0
local enginePitch = FeedbackConfig.IDLE_ENGINE_PITCH
-- Il timbro dell'auto in corsa, da CarConfig.
local carPitch = 1
local carSputter = 0
local carVolume = 1
-- Secondi in cui l'accelerazione deve ancora sfumare; infinito se non deve.
local gearFadeSeconds = math.huge

local SoundController = {}

local function createSound(name: string, asset: Types.SoundAsset, group: SoundGroup): Sound
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = SoundConfig.getUrl(asset)
	sound.Volume = asset.volume
	sound.PlaybackSpeed = asset.pitch or 1
	sound.SoundGroup = group
	sound.Parent = group
	return sound
end

local function createEffect(name: string): Sound
	return createSound(name, SoundConfig.EFFECTS[name], effectsGroup)
end

local function createEngine(name: string, asset: Types.SoundAsset): Sound
	local sound = createSound(name, asset, effectsGroup)
	sound.Volume = 0
	sound.Looped = true
	local margin = asset.loopMargin
	if margin then
		local function setLoop()
			-- La durata si conosce solo dopo il caricamento.
			if sound.TimeLength > margin * 2 then
				sound.LoopRegion = NumberRange.new(margin, sound.TimeLength - margin)
				sound.PlaybackRegionsEnabled = true
			end
		end
		sound.Loaded:Connect(setLoop)
	end
	return sound
end

local function createGroup(name: string): SoundGroup
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = SoundConfig.MASTER_VOLUME
	group.Parent = SoundService
	local equalizer = Instance.new("EqualizerSoundEffect")
	equalizer.LowGain = 0
	equalizer.MidGain = 0
	equalizer.HighGain = SoundConfig.HIGH_GAIN_DECIBELS
	equalizer.Parent = group
	return group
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

local function stopEvent()
	if eventSound then
		eventSound:Stop()
		eventSound = nil
	end
	worldEndSeconds = nil
end

-- Il motore al minimo, in attesa del semaforo.
function SoundController.startEngine(car: Types.CarData)
	stopEvent()
	local engineName = car.engineSound
	if not engineSounds[engineName].IsLoaded then
		engineName = SoundConfig.DEFAULT_ENGINE
	end
	engineSound:Stop()
	engineSound = engineSounds[engineName]
	carVolume = SoundConfig.ENGINES[engineName].volume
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

-- Il numero del momento fortuna si è allungato: più cifre ha, più il colpo è alto.
function SoundController.playDigit(digitCount: number)
	playClick("Good", FeedbackMath.getClickPitch(10 ^ digitCount))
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

-- Il suono dell'evento sfuma: la sua scena è finita.
function SoundController.fadeEvent()
	isEventFading = true
end

function SoundController.playRecord()
	playFrom(recordSound, 0)
end

-- Il momento fortuna è arrivato: ogni livello ha il suo suono.
function SoundController.playEvent(eventId: string)
	stopEvent()
	if eventId == LuckConfig.WORLD_END.id then
		worldEndSeconds = 0
		MusicFade.cut(musicFade)
		return
	end
	local event = LuckConfig.getEvent(eventId)
	local soundName = event and event.sound
	if not soundName then
		return
	end
	local sound = eventSounds[soundName]
	eventSound = sound
	eventVolume = SoundConfig.EVENTS[soundName].volume
	eventShare = 1
	isEventFading = false
	sound.Volume = eventVolume
	playFrom(sound, 0)
end

-- Da capo il suono dell'evento in corso: la scena dura più di lui.
function SoundController.replayEvent()
	if eventSound then
		playFrom(eventSound, 0)
	end
end

-- La musica della zona in cui si trova l'auto.
function SoundController.setZoneMusic(name: string)
	zoneMusic = name
end

-- name è una voce di SoundConfig.ATTRACTIONS.
function SoundController.playAttraction(name: string)
	attractionSounds[name]:Play()
end

-- Un colpo basso: l'auto trascinata dal razzo sbatte sull'asfalto.
function SoundController.playBounce()
	playClick("Good", FeedbackConfig.BOUNCE_PITCH)
end

-- Il silenzio di un evento molto raro: la musica si ferma di colpo e poi torna quella della zona.
function SoundController.setMusicStopped(isStopped: boolean)
	if isStopped and not isMusicStopped then
		MusicFade.cut(musicFade)
	end
	isMusicStopped = isStopped
end

-- In lobby la musica è sempre la sua, qualunque zona ci sia intorno.
function SoundController.setInLobby(isNowInLobby: boolean)
	isInLobby = isNowInLobby
	if isNowInLobby then
		stopEvent()
	end
end

-- Volumi scelti dal giocatore, da 0 a 1.
function SoundController.setVolumes(music: number, effects: number)
	musicGroup.Volume = SoundConfig.MASTER_VOLUME * music
	effectsGroup.Volume = SoundConfig.MASTER_VOLUME * effects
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
	engineSound.Volume += (engineVolume * carVolume - engineSound.Volume) * share
	local targetPitch = enginePitch * carPitch * FeedbackMath.getSputter(carSputter, os.clock())
	engineSound.PlaybackSpeed += (targetPitch - engineSound.PlaybackSpeed) * share
	if engineVolume == 0 and engineSound.Volume < SILENT_VOLUME then
		engineSound:Stop()
	end
end

local function updateEvent(frameSeconds: number)
	if not eventSound or not isEventFading then
		return
	end
	eventShare -= frameSeconds / SoundConfig.EVENT_FADE_SECONDS
	if eventShare <= 0 then
		eventSound:Stop()
		eventSound = nil
	else
		eventSound.Volume = eventVolume * eventShare
	end
end

local function getWantedMusic(): string?
	if worldEndSeconds then
		return if worldEndSeconds >= SoundConfig.WORLD_END_SILENCE_SECONDS then "WorldEnd" else nil
	end
	if isInLobby then
		return SoundConfig.LOBBY_MUSIC
	end
	return if isMusicStopped then nil else zoneMusic
end

local function updateMusic(frameSeconds: number)
	if worldEndSeconds then
		worldEndSeconds += frameSeconds
	end
	MusicFade.request(musicFade, getWantedMusic())
	MusicFade.advance(musicFade, frameSeconds)
	for index, deck in musicFade.decks do
		local sound = deckSounds[index]
		local name = deck.name
		if name ~= deckNames[index] then
			deckNames[index] = name
			sound:Stop()
			if name then
				sound.SoundId = SoundConfig.getUrl(SoundConfig.MUSIC[name])
				sound:Play()
			end
		end
		if name then
			sound.Volume = SoundConfig.MUSIC[name].volume * SoundConfig.MUSIC_VOLUME * deck.volume
		end
	end
end

local function onFrame(frameSeconds: number)
	updateEngine(frameSeconds)
	updateEvent(frameSeconds)
	updateMusic(frameSeconds)
end

function SoundController.init()
	effectsGroup = createGroup("Effects")
	musicGroup = createGroup("Music")
	for name, asset in SoundConfig.ENGINES do
		engineSounds[name] = createEngine(name, asset)
	end
	engineSound = engineSounds[SoundConfig.DEFAULT_ENGINE]
	for name, asset in SoundConfig.EVENTS do
		eventSounds[name] = createSound(name, asset, effectsGroup)
	end
	for name, asset in SoundConfig.ATTRACTIONS do
		attractionSounds[name] = createSound(name, asset, effectsGroup)
	end
	gearSound = createEffect("Gear")
	gearSound.PlaybackSpeed = FeedbackConfig.GEAR_PITCH
	burnedSound = createEffect("Burned")
	missSound = createEffect("Miss")
	hitSound = createEffect("Hit")
	perfectSound = createEffect("Perfect")
	recordSound = createEffect("Record")
	for index in musicFade.decks do
		local sound = Instance.new("Sound")
		sound.Name = `Deck{index}`
		sound.Volume = 0
		sound.Looped = true
		sound.SoundGroup = musicGroup
		sound.Parent = musicGroup
		deckSounds[index] = sound
	end
end

local function preload(sounds: { [any]: Sound }) -- any: elenchi e tabelle per nome
	local list: { Instance } = {}
	for _, sound in sounds do
		table.insert(list, sound)
	end
	ContentProvider:PreloadAsync(list, function(url: string, status: Enum.AssetFetchStatus)
		if status == Enum.AssetFetchStatus.Failure or status == Enum.AssetFetchStatus.TimedOut then
			warn(`Audio non caricato, resta muto: {url}`)
		end
	end)
end

function SoundController.start()
	RunService.PreRender:Connect(onFrame)
	UIController.addDataHandler(function(data: Types.PlayerData)
		SoundController.setVolumes(data.settings.music, data.settings.sfx)
	end)
	-- Senza precaricarli il primo click sarebbe muto. Prima ciò che serve subito.
	preload({
		engineSound,
		gearSound,
		burnedSound,
		missSound,
		hitSound,
		perfectSound,
		recordSound,
	})
	preload(engineSounds)
	preload(eventSounds)
	preload(attractionSounds)
end

return SoundController

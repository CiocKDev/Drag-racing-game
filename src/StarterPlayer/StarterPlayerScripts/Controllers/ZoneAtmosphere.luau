--!strict
-- Cielo, luce, foschia, particelle e musica della zona in cui si trova l'auto. Passando un portale la luce
-- sfuma in un attimo in quella nuova; l'ora del giorno cambia di colpo, coperta dal lampo.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local SoundController = require(script.Parent.SoundController)
local Types = require(ReplicatedStorage.Shared.Types)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)
local ZoneTransition = require(ReplicatedStorage.Shared.ZoneTransition)

-- Le particelle nascono in un riquadro davanti alla telecamera e le vengono incontro.
local MOTE_OFFSET = CFrame.new(0, 6, -110)
local MOTE_AREA = Vector3.new(170, 60, 1)
local MOTE_SPEED = 70
local MOTE_SECONDS = 1.6
local MOTES_PER_SECOND = 7

-- Il fondale del cielo sta oltre l'ultimo modulo di strada e segue la telecamera, che in corsa guarda
-- sempre avanti.
local SKY_DISTANCE = 4300
local SKY_BOTTOM = -100
local SKY_TOP = 3600
local SKY_WIDTH = 16000

-- Tutto ciò che sfuma da una zona all'altra.
type Mood = {
	skyLow: Color3,
	skyHigh: Color3,
	skyOpacity: number,
	brightness: number,
	ambient: Color3,
	fogDensity: number,
	fogHaze: number,
	fogColor: Color3,
	fogDecay: Color3,
	bloomIntensity: number,
}

local atmosphere: Atmosphere
local bloom: BloomEffect
local motePart: Part
local skyPart: Part
local skyBeam: Beam
local skyBottom: Attachment
local skyTop: Attachment
local skyDistance = SKY_DISTANCE
-- Per id della zona. Si creano una volta sola: al portale si accendono e si spengono.
local moteEmitters: { [string]: { ParticleEmitter } } = {}

local currentZoneId: string? = nil
local shownMood: Mood
local fromMood: Mood
local toMood: Mood
-- Secondi dal portale; nil se la luce è già quella della zona.
local blendSeconds: number? = nil
-- Il cielo di un evento molto raro, sopra quello della zona, e quanto se ne vede da 0 a 1.
local luckMood: Mood? = nil
local luckLook: Types.SkyLook? = nil
local luckShare = 0

local ZoneAtmosphere = {}

local function createMood(look: Types.SkyLook): Mood
	return {
		skyLow = Color3.fromHex(look.skyLowHex),
		skyHigh = Color3.fromHex(look.skyHighHex),
		skyOpacity = look.skyOpacity,
		brightness = look.brightness,
		ambient = Color3.fromHex(look.ambientHex),
		fogDensity = look.fogDensity,
		fogHaze = look.fogHaze,
		fogColor = Color3.fromHex(look.fogHex),
		fogDecay = Color3.fromHex(look.fogDecayHex),
		bloomIntensity = look.bloomIntensity,
	}
end

local function mixMoods(from: Mood, to: Mood, share: number): Mood
	local function mix(fromValue: number, toValue: number): number
		return fromValue + (toValue - fromValue) * share
	end
	return {
		skyLow = from.skyLow:Lerp(to.skyLow, share),
		skyHigh = from.skyHigh:Lerp(to.skyHigh, share),
		skyOpacity = mix(from.skyOpacity, to.skyOpacity),
		brightness = mix(from.brightness, to.brightness),
		ambient = from.ambient:Lerp(to.ambient, share),
		fogDensity = mix(from.fogDensity, to.fogDensity),
		fogHaze = mix(from.fogHaze, to.fogHaze),
		fogColor = from.fogColor:Lerp(to.fogColor, share),
		fogDecay = from.fogDecay:Lerp(to.fogDecay, share),
		bloomIntensity = mix(from.bloomIntensity, to.bloomIntensity),
	}
end

-- zoneMood è la luce della zona; sopra ci va quella dell'evento, se c'è.
local function showMood(zoneMood: Mood)
	shownMood = zoneMood
	local mood = if luckMood then mixMoods(zoneMood, luckMood, luckShare) else zoneMood
	skyBeam.Enabled = mood.skyOpacity > 0
	skyBeam.Color = ColorSequence.new(mood.skyLow, mood.skyHigh)
	skyBeam.Transparency = NumberSequence.new(1 - mood.skyOpacity)
	Lighting.Brightness = mood.brightness
	Lighting.Ambient = mood.ambient
	Lighting.OutdoorAmbient = mood.ambient
	atmosphere.Density = mood.fogDensity
	atmosphere.Haze = mood.fogHaze
	atmosphere.Color = mood.fogColor
	atmosphere.Decay = mood.fogDecay
	bloom.Intensity = mood.bloomIntensity
end

local function createMotes(look: Types.ZoneLook): { ParticleEmitter }
	local emitters: { ParticleEmitter } = {}
	for _, colorHex in look.moteHexes do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromHex(colorHex))
		-- Viaggiano con la telecamera: ferme nel mondo, a queste velocità sparirebbero subito.
		emitter.LockedToPart = true
		emitter.EmissionDirection = Enum.NormalId.Back
		emitter.Speed = NumberRange.new(MOTE_SPEED)
		emitter.Acceleration = Vector3.new(0, -look.moteFall, 0)
		emitter.Lifetime = NumberRange.new(MOTE_SECONDS)
		emitter.Rate = MOTES_PER_SECOND
		emitter.Size = NumberSequence.new(look.moteSizeStuds)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Parent = motePart
		table.insert(emitters, emitter)
	end
	return emitters
end

-- Il fondale deve stare oltre lo sfondo lontano della zona: più distante, è anche più grande.
local function setSkyScale(scale: number)
	skyDistance = SKY_DISTANCE * scale
	skyBottom.Position = Vector3.new(0, SKY_BOTTOM * scale, 0)
	skyTop.Position = Vector3.new(0, SKY_TOP * scale, 0)
	skyBeam.Width0 = SKY_WIDTH * scale
	skyBeam.Width1 = SKY_WIDTH * scale
end

-- Va chiamata quando la zona cambia. isInstant senza sfumatura: nuova corsa o ritorno in lobby.
function ZoneAtmosphere.setZone(zone: Types.ZoneData, isInstant: boolean)
	if isInstant then
		for _, emitters in moteEmitters do
			for _, emitter in emitters do
				emitter:Clear()
			end
		end
	end
	if zone.id ~= currentZoneId then
		for _, emitter in moteEmitters[currentZoneId or ""] or {} do
			emitter.Enabled = false
		end
		for _, emitter in moteEmitters[zone.id] do
			emitter.Enabled = true
			if not isInstant then
				emitter:Emit(FeedbackConfig.PORTAL_MOTES_PER_COLOR)
			end
		end
		currentZoneId = zone.id
		Lighting.ClockTime = zone.look.clockTime
		setSkyScale(if zone.horizon then zone.horizon.skyScale else 1)
		SoundController.setZoneMusic(zone.look.music)
		toMood = createMood(zone.look)
		fromMood = shownMood
		blendSeconds = 0
	end
	if isInstant then
		blendSeconds = nil
		showMood(toMood)
	end
end

-- Il cielo di un evento molto raro: share da 0, quello della zona, a 1.
function ZoneAtmosphere.setLuckSky(look: Types.SkyLook?, share: number)
	if look == luckLook and share == luckShare then
		return
	end
	if look ~= luckLook then
		luckLook = look
		luckMood = if look then createMood(look) else nil
	end
	luckShare = share
	showMood(shownMood)
end

local function onFrame(frameSeconds: number)
	local camera = workspace.CurrentCamera
	if camera then
		motePart.CFrame = camera.CFrame * MOTE_OFFSET
		local position = camera.CFrame.Position
		skyPart.CFrame = CFrame.new(position.X, 0, position.Z - skyDistance)
	end
	if blendSeconds then
		local seconds = blendSeconds + frameSeconds
		local share = ZoneTransition.getBlend(seconds)
		blendSeconds = if share < 1 then seconds else nil
		showMood(mixMoods(fromMood, toMood, share))
	end
end

local function createHiddenPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = size
	part.Parent = workspace
	return part
end

-- Una striscia verticale larghissima, dall'orizzonte in su.
local function createSky(): Beam
	skyBottom = Instance.new("Attachment")
	skyBottom.Parent = skyPart
	skyTop = Instance.new("Attachment")
	skyTop.Parent = skyPart
	local beam = Instance.new("Beam")
	beam.Attachment0 = skyBottom
	beam.Attachment1 = skyTop
	beam.CurveSize0 = 0
	beam.CurveSize1 = 0
	beam.FaceCamera = true
	beam.LightInfluence = 0
	beam.LightEmission = 0
	beam.Parent = skyPart
	return beam
end

function ZoneAtmosphere.init()
	atmosphere = Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
	bloom = Instance.new("BloomEffect")
	bloom.Size = 18
	bloom.Threshold = 1.4
	bloom.Parent = Lighting

	motePart = createHiddenPart("Motes", MOTE_AREA)
	skyPart = createHiddenPart("ZoneSky", Vector3.one)
	skyBeam = createSky()
	setSkyScale(1)

	for _, zone in ZoneConfig.ZONES do
		moteEmitters[zone.id] = createMotes(zone.look)
	end
	toMood = createMood(ZoneConfig.ZONES[1].look)
	showMood(toMood)
end

function ZoneAtmosphere.start()
	RunService.PreRender:Connect(onFrame)
end

return ZoneAtmosphere

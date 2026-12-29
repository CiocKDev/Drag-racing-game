--!strict
-- Cielo, luce, foschia, lucine e musica della zona in cui si trova l'auto. Le zone ancora senza look
-- hanno la luce di partenza di Roblox.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SoundController = require(script.Parent.SoundController)
local Types = require(ReplicatedStorage.Shared.Types)

-- Le lucine nascono in un riquadro davanti alla telecamera e le vengono incontro.
local MOTE_OFFSET = CFrame.new(0, 6, -110)
local MOTE_AREA = Vector3.new(170, 60, 1)
local MOTE_SPEED = 70
local MOTE_SECONDS = 1.6
local MOTES_PER_SECOND = 7

local atmosphere: Atmosphere
local bloom: BloomEffect
local motePart: Part
local currentZoneId: string? = nil

local initialClockTime = 0
local initialBrightness = 0
local initialAmbient = Color3.new()
local initialOutdoorAmbient = Color3.new()

local ZoneAtmosphere = {}

local function setMotes(colorHexes: { string })
	motePart:ClearAllChildren()
	for _, colorHex in colorHexes do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(Color3.fromHex(colorHex))
		-- Viaggiano con la telecamera: ferme nel mondo, a queste velocità sparirebbero subito.
		emitter.LockedToPart = true
		emitter.EmissionDirection = Enum.NormalId.Back
		emitter.Speed = NumberRange.new(MOTE_SPEED)
		emitter.Lifetime = NumberRange.new(MOTE_SECONDS)
		emitter.Rate = MOTES_PER_SECOND
		emitter.Size = NumberSequence.new(0.7)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Parent = motePart
	end
end

-- Si può chiamare a ogni fotogramma: fa qualcosa solo quando la zona cambia.
function ZoneAtmosphere.setZone(zone: Types.ZoneData)
	if zone.id == currentZoneId then
		return
	end
	currentZoneId = zone.id
	local look = zone.look
	SoundController.setMusic(if look then look.musicId else nil)
	setMotes(if look then look.moteHexes else {})
	bloom.Enabled = look ~= nil
	atmosphere.Parent = if look then Lighting else nil
	if not look then
		Lighting.ClockTime = initialClockTime
		Lighting.Brightness = initialBrightness
		Lighting.Ambient = initialAmbient
		Lighting.OutdoorAmbient = initialOutdoorAmbient
		return
	end
	Lighting.ClockTime = look.clockTime
	Lighting.Brightness = look.brightness
	Lighting.Ambient = Color3.fromHex(look.ambientHex)
	Lighting.OutdoorAmbient = Color3.fromHex(look.ambientHex)
	atmosphere.Density = look.fogDensity
	atmosphere.Haze = look.fogHaze
	atmosphere.Color = Color3.fromHex(look.fogHex)
	atmosphere.Decay = Color3.fromHex(look.fogDecayHex)
	bloom.Intensity = look.bloomIntensity
end

local function followCamera()
	local camera = workspace.CurrentCamera
	if camera then
		motePart.CFrame = camera.CFrame * MOTE_OFFSET
	end
end

function ZoneAtmosphere.init()
	initialClockTime = Lighting.ClockTime
	initialBrightness = Lighting.Brightness
	initialAmbient = Lighting.Ambient
	initialOutdoorAmbient = Lighting.OutdoorAmbient

	atmosphere = Instance.new("Atmosphere")
	bloom = Instance.new("BloomEffect")
	bloom.Size = 18
	bloom.Threshold = 1.4
	bloom.Enabled = false
	bloom.Parent = Lighting

	motePart = Instance.new("Part")
	motePart.Name = "Motes"
	motePart.Anchored = true
	motePart.CanCollide = false
	motePart.CanQuery = false
	motePart.CanTouch = false
	motePart.Transparency = 1
	motePart.Size = MOTE_AREA
	motePart.Parent = workspace
end

function ZoneAtmosphere.start()
	RunService.PreRender:Connect(followCamera)
end

return ZoneAtmosphere

--!strict
-- Effetti visivi della corsa: colpo di telecamera a ogni cambio marcia e a ogni portale, coriandoli del
-- record.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local Types = require(ReplicatedStorage.Shared.Types)

local CONFETTI_COLORS = {
	Color3.fromRGB(255, 80, 90),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(80, 220, 110),
	Color3.fromRGB(70, 160, 255),
	Color3.fromRGB(220, 100, 255),
}
-- Davanti alla telecamera, in alto: a questa velocità quelli lasciati sul cartello non si vedrebbero.
local CONFETTI_OFFSET = CFrame.new(0, 7, -24)

local confettiPart: Part
local confettiEmitters: { ParticleEmitter } = {}

local shakeSeconds = math.huge
local shakeDegrees = 0
local zoomDegrees = 0

local VFXController = {}

local function getRandomAngle(maxDegrees: number): number
	return math.rad(maxDegrees * (2 * math.random() - 1))
end

local function kickCamera(kick: Types.ShiftKick)
	shakeSeconds = 0
	shakeDegrees = kick.shakeDegrees
	zoomDegrees = kick.zoomDegrees
end

function VFXController.playShift(quality: Types.ClickQuality)
	kickCamera(FeedbackConfig.SHIFT_KICKS[quality])
end

-- La visuale si allarga di colpo attraversando un portale.
function VFXController.playPortal()
	kickCamera(FeedbackConfig.PORTAL_KICK)
end

-- Va chiamata a ogni fotogramma dopo CameraController, che rimette la telecamera al suo posto.
function VFXController.updateCamera(frameSeconds: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	confettiPart.CFrame = camera.CFrame * CONFETTI_OFFSET
	shakeSeconds += frameSeconds
	local strength = FeedbackMath.getShakeStrength(shakeSeconds)
	-- Chi ha chiesto a Roblox meno movimento non riceve scossoni.
	if GuiService.ReducedMotionEnabled then
		strength = 0
	end
	camera.FieldOfView = FeedbackConfig.FIELD_OF_VIEW_DEGREES + zoomDegrees * strength
	if strength > 0 then
		local degrees = shakeDegrees * strength
		camera.CFrame *= CFrame.Angles(
			getRandomAngle(degrees),
			getRandomAngle(degrees),
			getRandomAngle(degrees)
		)
	end
end

-- Il cartello del record esplode in coriandoli.
function VFXController.playConfetti()
	for _, emitter in confettiEmitters do
		emitter:Emit(FeedbackConfig.CONFETTI_PER_COLOR)
	end
end

function VFXController.reset()
	for _, emitter in confettiEmitters do
		emitter:Clear()
	end
	shakeSeconds = math.huge
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = FeedbackConfig.FIELD_OF_VIEW_DEGREES
	end
end

function VFXController.init()
	confettiPart = Instance.new("Part")
	confettiPart.Name = "Confetti"
	confettiPart.Anchored = true
	confettiPart.CanCollide = false
	confettiPart.CanQuery = false
	confettiPart.CanTouch = false
	confettiPart.Transparency = 1
	confettiPart.Size = Vector3.new(30, 4, 4)
	for _, color in CONFETTI_COLORS do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/SquareParticle.png"
		emitter.Color = ColorSequence.new(color)
		emitter.Enabled = false
		-- I coriandoli viaggiano con l'auto.
		emitter.LockedToPart = true
		emitter.Lifetime =
			NumberRange.new(FeedbackConfig.CONFETTI_SECONDS / 2, FeedbackConfig.CONFETTI_SECONDS)
		emitter.Speed = NumberRange.new(4, 14)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -14, 0)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-360, 360)
		emitter.Size = NumberSequence.new(0.5)
		emitter.LightInfluence = 0
		emitter.Parent = confettiPart
		table.insert(confettiEmitters, emitter)
	end
	confettiPart.Parent = workspace
end

return VFXController

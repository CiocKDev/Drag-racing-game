--!strict
-- Effetti visivi della corsa: per ora il colpo di telecamera a ogni cambio marcia.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)

local shakeSeconds = math.huge
local shakeDegrees = 0
local zoomDegrees = 0

local VFXController = {}

local function getRandomAngle(maxDegrees: number): number
	return math.rad(maxDegrees * (2 * math.random() - 1))
end

function VFXController.playShift(isHit: boolean)
	shakeSeconds = 0
	shakeDegrees = if isHit
		then FeedbackConfig.HIT_SHAKE_DEGREES
		else FeedbackConfig.MISS_SHAKE_DEGREES
	zoomDegrees = if isHit
		then FeedbackConfig.HIT_ZOOM_DEGREES
		else FeedbackConfig.MISS_ZOOM_DEGREES
end

-- Va chiamata a ogni fotogramma dopo CameraController, che rimette la telecamera al suo posto.
function VFXController.updateCamera(frameSeconds: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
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

function VFXController.reset()
	shakeSeconds = math.huge
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = FeedbackConfig.FIELD_OF_VIEW_DEGREES
	end
end

return VFXController

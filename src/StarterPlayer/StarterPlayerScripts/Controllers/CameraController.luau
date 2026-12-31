--!strict
-- Telecamera: in corsa le inquadrature di CameraMotion, in lobby quella normale di Roblox.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.CameraConfig)
local CameraMotion = require(ReplicatedStorage.Shared.CameraMotion)
local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local Types = require(ReplicatedStorage.Shared.Types)

export type RaceView = {
	-- Secondi dal verde; nil se il server non l'ha ancora comunicato.
	elapsedSeconds: number?,
	-- La corsa di chi guarda; nil prima della partenza.
	run: Types.Run?,
	-- Ciò che si segue: la propria auto o, per chi non è partito, quella di un avversario.
	roadPosition: Vector3,
	speed: number,
	-- I punti dell'asfalto sotto tutte le auto, compresa quella che si segue.
	carPositions: { Vector3 },
	-- Il primo piano del momento fortuna: vedi LuckMotion.getCameraShares.
	closeShare: number,
	hoodShare: number,
	-- Quanto si è alzata prima e dopo un viaggio: vedi TravelMotion.getRiseShare.
	riseShare: number,
}

local CameraController = {}

local function show(shot: Types.CameraShot, origin: Vector3, fieldOfView: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	-- Va ripetuto: Roblox rimette la telecamera normale quando il personaggio appare.
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = fieldOfView
	camera.CFrame = CFrame.lookAt(
		origin + Vector3.new(shot.x, shot.y, shot.z),
		origin + Vector3.new(shot.lookX, shot.lookY, shot.lookZ)
	)
end

-- La stessa inquadratura, ma con le distanze dal centro della strada all'origine del mondo.
local function toWorld(shot: Types.CameraShot, origin: Vector3): Types.CameraShot
	return {
		x = shot.x + origin.X,
		y = shot.y + origin.Y,
		z = shot.z + origin.Z,
		lookX = shot.lookX + origin.X,
		lookY = shot.lookY + origin.Y,
		lookZ = shot.lookZ + origin.Z,
	}
end

-- roadPosition è il punto dell'asfalto sotto l'auto: i suoi saltelli non scuotono la telecamera.
function CameraController.follow(roadPosition: Vector3)
	show(CameraConfig.CHASE, roadPosition, FeedbackConfig.FIELD_OF_VIEW_DEGREES)
end

-- Prima del verde: il giro attorno alle auto. Restituisce false quando tocca
-- all'inquadratura del semaforo.
local function showPresentation(view: RaceView, elapsedSeconds: number): boolean
	local lowShare = CameraMotion.getLowShare(elapsedSeconds)
	if lowShare >= 1 then
		return false
	end
	local center = Vector3.zero
	for _, position in view.carPositions do
		center += position / #view.carPositions
	end
	local shot = CameraMotion.mix(
		toWorld(CameraMotion.getOrbitShot(elapsedSeconds), center),
		toWorld(CameraConfig.LOW, view.roadPosition),
		lowShare
	)
	show(shot, Vector3.zero, FeedbackConfig.FIELD_OF_VIEW_DEGREES)
	return true
end

-- Va chiamata a ogni fotogramma della gara, dopo aver spostato le auto.
function CameraController.updateRace(view: RaceView)
	-- Chi ha chiesto a Roblox meno movimento resta sempre dietro l'auto.
	if GuiService.ReducedMotionEnabled then
		CameraController.follow(view.roadPosition)
		return
	end
	local elapsedSeconds = view.elapsedSeconds or -math.huge
	if elapsedSeconds < 0 and showPresentation(view, elapsedSeconds) then
		return
	end
	local finishSeconds = RaceConfig.DURATION_SECONDS
	local stopSeconds = finishSeconds + RaceConfig.BRAKE_SECONDS
	if view.run and view.run.hasStarted then
		finishSeconds = RaceMath.getFinishSeconds(view.run)
		stopSeconds = math.max(RaceMath.getStopSeconds(view.run), finishSeconds)
	end
	local side = if view.roadPosition.X > 0 then -1 else 1
	local cover = 0
	for _, position in view.carPositions do
		local offset = position - view.roadPosition
		cover = math.max(cover, CameraMotion.getStopCover(side, offset.X, offset.Z))
	end
	local shot = CameraMotion.getCarShot(elapsedSeconds, finishSeconds, stopSeconds, side, cover)
	shot = CameraMotion.addLuckShot(shot, view.closeShare, view.hoodShare, side, cover)
	show(
		CameraMotion.mix(shot, CameraConfig.RISE, view.riseShare),
		view.roadPosition,
		FeedbackConfig.FIELD_OF_VIEW_DEGREES
			+ FeedbackMath.getRush(view.speed) * CameraConfig.RUSH_FIELD_OF_VIEW_DEGREES
	)
end

-- La mappa in miniatura di MapView: origin è il suo centro nel mondo.
function CameraController.showMap(shot: Types.CameraShot, origin: Vector3)
	show(shot, origin, FeedbackConfig.FIELD_OF_VIEW_DEGREES)
end

-- Ridà la telecamera al personaggio, che cammina in lobby.
function CameraController.followCharacter(humanoid: Humanoid)
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraSubject = humanoid
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = FeedbackConfig.FIELD_OF_VIEW_DEGREES
	end
end

return CameraController

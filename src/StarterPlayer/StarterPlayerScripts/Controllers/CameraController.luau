--!strict
-- Telecamera: in corsa le inquadrature di CameraMotion, in lobby quella normale di Roblox.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraConfig = require(ReplicatedStorage.Shared.CameraConfig)
local CameraMotion = require(ReplicatedStorage.Shared.CameraMotion)
local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local MapOverview = require(script.Parent.MapOverview)
local MapStreamer = require(script.Parent.MapStreamer)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local RacerTags = require(script.Parent.RacerTags)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)

local RECORD_COLOR = Color3.fromRGB(255, 200, 40)
-- Il segnalino sta appena sopra il tetto.
local TAG_HEIGHT = Vector3.new(0, 5, 0)

export type RacerView = {
	name: string,
	color: Color3,
	-- Il punto dell'asfalto sotto l'auto, e i metri a cui è disegnata.
	roadPosition: Vector3,
	distance: number,
}

export type RaceView = {
	-- Secondi dal verde; nil se il server non l'ha ancora comunicato.
	elapsedSeconds: number?,
	-- La corsa di chi guarda; nil prima della partenza.
	run: Types.Run?,
	-- Ciò che si segue: la propria auto o, per chi non è partito, quella di un avversario.
	roadPosition: Vector3,
	speed: number,
	-- Il primo è chi guarda.
	racers: { RacerView },
	recordDistance: number,
}

-- Zoom sullo schermo, da 0 a 1, e se passa dalla mappa.
local shownZoom = 0
local isMapZoom = false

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

type Tag = { distance: number, position: Vector3, text: string, color: Color3 }

-- Chi è più avanti ha il segnalino più alto: così i nomi non si coprono.
local function showTags(tags: { Tag })
	table.sort(tags, function(first: Tag, second: Tag): boolean
		return first.distance < second.distance
	end)
	for index, tag in tags do
		RacerTags.show(index, tag.position, tag.text, tag.color)
	end
	RacerTags.hideFrom(#tags + 1)
end

local function showRacerTags(racers: { RacerView })
	local tags: { Tag } = {}
	for _, racer in racers do
		table.insert(tags, {
			distance = racer.distance,
			position = racer.roadPosition + TAG_HEIGHT,
			text = racer.name,
			color = racer.color,
		})
	end
	showTags(tags)
end

local function showMapTags(view: RaceView, hasRacers: boolean)
	local tags: { Tag } = {}
	if hasRacers then
		for _, racer in view.racers do
			table.insert(tags, {
				distance = racer.distance,
				position = MapOverview.getPosition(racer.distance, racer.roadPosition.X),
				text = racer.name,
				color = racer.color,
			})
		end
	end
	if view.recordDistance > 0 then
		table.insert(tags, {
			distance = view.recordDistance,
			position = MapOverview.getPosition(view.recordDistance, 0),
			text = Texts.formatRecord(view.recordDistance),
			color = RECORD_COLOR,
		})
	end
	showTags(tags)
end

-- Prima del verde: il volo sulla mappa, poi il giro attorno alle auto. Restituisce false quando tocca
-- all'inquadratura del semaforo.
local function showPresentation(view: RaceView, elapsedSeconds: number): boolean
	local lowShare = CameraMotion.getLowShare(elapsedSeconds)
	if lowShare >= 1 then
		return false
	end
	local fieldOfView = FeedbackConfig.FIELD_OF_VIEW_DEGREES
	local flightShare = CameraMotion.getFlightShare(elapsedSeconds)
	if flightShare then
		showMapTags(view, false)
		local shot = CameraMotion.getFlightShot(flightShare, MapOverview.LENGTH_STUDS)
		show(shot, MapOverview.ORIGIN, fieldOfView)
		return true
	end
	RacerTags.hideFrom(1)
	local center = Vector3.zero
	for _, racer in view.racers do
		center += racer.roadPosition / #view.racers
	end
	local shot = CameraMotion.mix(
		toWorld(CameraMotion.getOrbitShot(elapsedSeconds), center),
		toWorld(CameraConfig.LOW, view.roadPosition),
		lowShare
	)
	show(shot, Vector3.zero, fieldOfView)
	return true
end

local function getSpread(racers: { RacerView }): (number, number)
	local nearZ, farZ = -math.huge, math.huge
	for _, racer in racers do
		nearZ = math.max(nearZ, racer.roadPosition.Z)
		farZ = math.min(farZ, racer.roadPosition.Z)
	end
	return nearZ, farZ
end

local function updateZoom(view: RaceView, elapsedSeconds: number, frameSeconds: number)
	local zoom, isFinal = 0, false
	if view.run then
		zoom, isFinal = CameraMotion.getZoom(view.run, elapsedSeconds)
	end
	if shownZoom == 0 and zoom > 0 then
		local nearZ, farZ = getSpread(view.racers)
		isMapZoom = isFinal or nearZ - farZ > CameraConfig.ZOOM_MAX_SPREAD_STUDS
		MapStreamer.setFarRoad(if isMapZoom then nil else view.racers[1].distance)
	end
	shownZoom = math.max(zoom, shownZoom - frameSeconds / CameraConfig.ZOOM_RETURN_SECONDS, 0)
	if shownZoom == 0 then
		MapStreamer.setFarRoad(nil)
		RacerTags.hideFrom(1)
	end
end

-- Va chiamata a ogni fotogramma della gara, dopo aver spostato le auto.
function CameraController.updateRace(view: RaceView, frameSeconds: number)
	-- Chi ha chiesto a Roblox meno movimento resta sempre dietro l'auto.
	if GuiService.ReducedMotionEnabled then
		CameraController.follow(view.roadPosition)
		return
	end
	local elapsedSeconds = view.elapsedSeconds or -math.huge
	if elapsedSeconds < 0 and showPresentation(view, elapsedSeconds) then
		return
	end
	updateZoom(view, elapsedSeconds, frameSeconds)

	local finishSeconds = RaceConfig.DURATION_SECONDS
	local stopSeconds = finishSeconds + RaceConfig.BRAKE_SECONDS
	if view.run and view.run.hasStarted then
		finishSeconds = RaceMath.getFinishSeconds(view.run)
		stopSeconds = math.max(RaceMath.getStopSeconds(view.run), finishSeconds)
	end
	local side = if view.roadPosition.X > 0 then -1 else 1
	local shot = toWorld(
		CameraMotion.getCarShot(elapsedSeconds, finishSeconds, stopSeconds, side),
		view.roadPosition
	)
	local baseDegrees = FeedbackConfig.FIELD_OF_VIEW_DEGREES
	local rushDegrees = FeedbackMath.getRush(view.speed)
		* CameraConfig.RUSH_FIELD_OF_VIEW_DEGREES
		* (1 - shownZoom)
	local fieldOfView = baseDegrees + rushDegrees
	if shownZoom == 0 then
		show(shot, Vector3.zero, fieldOfView)
		return
	end
	if not isMapZoom then
		local nearZ, farZ = getSpread(view.racers)
		showRacerTags(view.racers)
		shot = CameraMotion.mix(shot, CameraMotion.getZoomShot(nearZ, farZ), shownZoom)
		show(shot, Vector3.zero, fieldOfView)
		return
	end
	local riseShare = CameraConfig.MAP_RISE_SHARE
	if shownZoom < riseShare then
		RacerTags.hideFrom(1)
		local risen = toWorld(CameraConfig.RISE, view.roadPosition)
		show(CameraMotion.mix(shot, risen, shownZoom / riseShare), Vector3.zero, fieldOfView)
		return
	end
	showMapTags(view, true)
	local own = view.racers[1]
	shot = CameraMotion.mix(
		toWorld(CameraConfig.RISE, MapOverview.getPosition(own.distance, own.roadPosition.X)),
		toWorld(CameraMotion.getMapShot(MapOverview.LENGTH_STUDS), MapOverview.ORIGIN),
		(shownZoom - riseShare) / (1 - riseShare)
	)
	show(shot, Vector3.zero, baseDegrees)
end

-- Toglie dallo schermo ciò che resta di uno zoom interrotto.
function CameraController.reset()
	shownZoom = 0
	isMapZoom = false
	RacerTags.hideFrom(1)
	MapStreamer.setFarRoad(nil)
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

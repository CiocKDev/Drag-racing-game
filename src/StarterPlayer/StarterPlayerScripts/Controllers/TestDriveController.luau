--!strict
-- Prove, solo in Studio. Il tasto T porta l'auto fino in fondo alla strada, poi scrive l'esito nella
-- Output. I numeri scelgono l'evento del prossimo momento fortuna: da 1 a 5 i livelli, 6 FINE DEL
-- MONDO, da 7 a 9 quelli delle auto leggendarie, 0 nessun evento.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraController = require(script.Parent.CameraController)
local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local CarRenderer = require(script.Parent.CarRenderer)
local LuckConfig = require(ReplicatedStorage.Shared.LuckConfig)
local MapStreamer = require(script.Parent.MapStreamer)
local RaceController = require(script.Parent.RaceController)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local Texts = require(ReplicatedStorage.Shared.Texts)
local UIController = require(script.Parent.UIController)
local VFXController = require(script.Parent.VFXController)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

local TEST_KEY = Enum.KeyCode.T
local EVENT_KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Zero] = LuckConfig.EVENTS[1].id,
	[Enum.KeyCode.One] = LuckConfig.EVENTS[2].id,
	[Enum.KeyCode.Two] = LuckConfig.EVENTS[3].id,
	[Enum.KeyCode.Three] = LuckConfig.EVENTS[4].id,
	[Enum.KeyCode.Four] = LuckConfig.EVENTS[5].id,
	[Enum.KeyCode.Five] = LuckConfig.EVENTS[6].id,
	[Enum.KeyCode.Six] = LuckConfig.WORLD_END.id,
	[Enum.KeyCode.Seven] = LuckConfig.OWN_EVENTS.DeepDrift.id,
	[Enum.KeyCode.Eight] = LuckConfig.OWN_EVENTS.Glitch.id,
	[Enum.KeyCode.Nine] = LuckConfig.OWN_EVENTS.NovaPrime.id,
}
-- Più lunga di una gara intera: alla fine il server ha già chiuso quella interrotta.
local DRIVE_SECONDS = 30

local TestDriveController = {}

local function startDrive()
	if not RaceController.stopRace() then
		return
	end
	local car = CarRenderer.create(
		CarConfig.CARS[CarConfig.DEFAULT_CAR_ID],
		RaceMath.getCenterLane(),
		"",
		{}
	)
	CarRenderer.addDriver(car, Players.LocalPlayer)
	ReplicatedStorage.Remotes.RaceSetup.OnClientEvent:Once(function()
		CarRenderer.destroy(car)
	end)
	UIController.showRace()
	UIController.setStartVisible(false)
	UIController.showMessage("")

	local road = workspace:FindFirstChild("Road") :: Model
	local startCount = #road:GetDescendants()
	local minCount, maxCount = startCount, startCount
	local longestFrameSeconds = 0
	local elapsedSeconds = 0
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function(frameSeconds: number)
		elapsedSeconds = math.min(elapsedSeconds + frameSeconds, DRIVE_SECONDS)
		longestFrameSeconds = math.max(longestFrameSeconds, frameSeconds)
		-- Parte e si ferma piano; a metà strada va al doppio della velocità media.
		local progress = (1 - math.cos(math.pi * elapsedSeconds / DRIVE_SECONDS)) / 2
		local distance = ZoneConfig.ROAD_LENGTH * progress
		CarRenderer.update(car, distance, frameSeconds)
		CameraController.follow(CarRenderer.getRoadPosition(car))
		local enteredZone = MapStreamer.update(distance)
		if enteredZone then
			UIController.showZoneName(enteredZone, true)
			VFXController.playPortal()
		end
		VFXController.updateCamera(frameSeconds)
		UIController.updateBounces(frameSeconds)
		UIController.setDistance(distance)
		UIController.setTimeLeft(DRIVE_SECONDS - elapsedSeconds)

		local count = #road:GetDescendants()
		minCount = math.min(minCount, count)
		maxCount = math.max(maxCount, count)
		if elapsedSeconds >= DRIVE_SECONDS then
			connection:Disconnect()
			print(
				`Prova della strada: {distance} m, oggetti in memoria da {minCount} a {maxCount}, fotogramma più lungo {math.round(
					longestFrameSeconds * 1000
				)} ms`
			)
			UIController.showResult(Texts.TEST_DRIVE_FINISHED, {
				userId = Players.LocalPlayer.UserId,
				place = 1,
				isTied = false,
				hasLeft = false,
				distance = distance,
			})
		end
	end)
end

function TestDriveController.start()
	if not RunService:IsStudio() then
		return
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, isHandledByInterface: boolean)
		if isHandledByInterface then
			return
		end
		local eventId = EVENT_KEYS[input.KeyCode]
		if input.KeyCode == TEST_KEY then
			startDrive()
		elseif eventId then
			ReplicatedStorage.Remotes.ForceEvent:FireServer(eventId)
		end
	end)
end

return TestDriveController

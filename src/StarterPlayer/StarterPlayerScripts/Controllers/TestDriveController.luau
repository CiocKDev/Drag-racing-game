--!strict
-- Prova della strada, solo in Studio: il tasto T porta l'auto fino in fondo, poi scrive l'esito
-- nella Output.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraController = require(script.Parent.CameraController)
local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local CarRenderer = require(script.Parent.CarRenderer)
local MapStreamer = require(script.Parent.MapStreamer)
local RaceController = require(script.Parent.RaceController)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local Texts = require(ReplicatedStorage.Shared.Texts)
local UIController = require(script.Parent.UIController)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

local TEST_KEY = Enum.KeyCode.T
-- Più lunga di una gara intera: alla fine il server ha già chiuso quella interrotta.
local DRIVE_SECONDS = 30

local TestDriveController = {}

local function startDrive()
	if not RaceController.stopRace() then
		return
	end
	local car =
		CarRenderer.create(CarConfig.CARS[CarConfig.DEFAULT_CAR_ID], RaceMath.getCenterLane())
	ReplicatedStorage.Remotes.RaceSetup.OnClientEvent:Once(function()
		car:Destroy()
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
		CarRenderer.setDistance(car, distance)
		CameraController.follow(car)
		MapStreamer.update(distance)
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
			UIController.showResult(Texts.TEST_DRIVE_FINISHED, distance, nil)
		end
	end)
end

function TestDriveController.start()
	if not RunService:IsStudio() then
		return
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, isHandledByInterface: boolean)
		if input.KeyCode == TEST_KEY and not isHandledByInterface then
			startDrive()
		end
	end)
end

return TestDriveController

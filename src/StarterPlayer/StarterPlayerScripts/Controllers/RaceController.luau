--!strict
-- Conduce la corsa sul client: semaforo, partenza, corsa e arresto.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local CameraController = require(script.Parent.CameraController)
local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local CarRenderer = require(script.Parent.CarRenderer)
local InputController = require(script.Parent.InputController)
local MapStreamer = require(script.Parent.MapStreamer)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)

local LIGHTS_SECONDS = RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS
-- Per quanto restano sullo schermo il semaforo e il giudizio dopo la partenza.
local START_DISPLAY_SECONDS = 2

local RaceController = {}

-- Il personaggio vero resta fermo sulla piattaforma nascosta (Lobby/HiddenArea).
local function freezeCharacter(character: Model)
	local rootPart = character:WaitForChild("HumanoidRootPart", 10)
	if rootPart and rootPart:IsA("BasePart") then
		rootPart.Anchored = true
	else
		warn("Personaggio senza HumanoidRootPart: non è stato fermato")
	end
end

local function runRace(carData: Types.CarData)
	local car = CarRenderer.create(carData)
	local greenAt = workspace:GetServerTimeNow() + RaceConfig.READY_SECONDS + LIGHTS_SECONDS
	-- Una partenza bruciata chiude la corsa in anticipo.
	local finishAt = greenAt + RaceConfig.DURATION_SECONDS
	local pressedAt: number? = nil
	local run: Types.Run? = nil
	local isBurned = false
	local isStartDisplayed = true
	local isFinished = false
	local frameConnection: RBXScriptConnection

	local function startRun(startResult: Types.StartResult)
		InputController.setHandlers(nil, nil)
		pressedAt = nil
		run = RaceMath.newRun(carData, startResult)
		UIController.showStartResult(startResult)
		if startResult.isBurned then
			isBurned = true
			finishAt = workspace:GetServerTimeNow() + RaceConfig.BURNED_END_SECONDS
			CarRenderer.playBurnedStart(car)
		end
	end

	local function onPressed(inputAt: number)
		-- Prima della prima luce il motore non si carica.
		if inputAt >= greenAt - LIGHTS_SECONDS then
			pressedAt = inputAt
			UIController.showMessage("")
		end
	end

	local function onReleased(inputAt: number)
		if not pressedAt then
			return
		end
		local startResult = RaceMath.judgeStart(inputAt - pressedAt, inputAt - greenAt)
		if startResult then
			startRun(startResult)
		else
			pressedAt = nil
			UIController.setCharge(0)
			UIController.showMessage(Texts.EARLY_RELEASE)
		end
	end

	local function onFrame()
		local now = workspace:GetServerTimeNow()
		local elapsedSeconds = now - greenAt

		if pressedAt then
			local holdSeconds = now - pressedAt
			UIController.setCharge(holdSeconds)
			-- Il motore si brucia anche se il tasto è ancora premuto.
			if RaceMath.isEngineBurned(holdSeconds) then
				onReleased(now)
			end
		elseif not run and elapsedSeconds >= RaceConfig.AUTO_START_SECONDS then
			startRun(RaceMath.getAutomaticStart())
		end

		if isStartDisplayed then
			UIController.setTrafficLight(
				RaceMath.getLitYellowCount(-elapsedSeconds),
				elapsedSeconds >= 0
			)
			if
				run
				and not isBurned
				and elapsedSeconds >= run.departDelay + START_DISPLAY_SECONDS
			then
				isStartDisplayed = false
				UIController.setStartVisible(false)
				UIController.showMessage("")
			end
		end

		if run then
			RaceMath.advance(run, elapsedSeconds)
			CarRenderer.setDistance(car, RaceMath.getVisualDistance(run, elapsedSeconds))
			UIController.setDistance(run.distance)
		end
		UIController.setTimeLeft(
			math.clamp(RaceConfig.DURATION_SECONDS - elapsedSeconds, 0, RaceConfig.DURATION_SECONDS)
		)
		CameraController.follow(car)

		if not isFinished and now >= finishAt then
			isFinished = true
			if isBurned then
				-- "MOTORE BRUCIATO!" resta sullo schermo come motivo degli 0 metri.
				UIController.setStartVisible(false)
				UIController.setTimeLeft(0)
				frameConnection:Disconnect()
			else
				UIController.showMessage(Texts.RACE_FINISHED)
			end
		end
		if elapsedSeconds >= RaceConfig.DURATION_SECONDS + RaceConfig.BRAKE_SECONDS then
			frameConnection:Disconnect()
		end
	end

	UIController.setDistance(0)
	UIController.showMessage(Texts.RACE_READY)
	InputController.setHandlers(onPressed, onReleased)
	frameConnection = RunService.PreRender:Connect(onFrame)
end

function RaceController.start()
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(freezeCharacter)
	if player.Character then
		task.spawn(freezeCharacter, player.Character)
	end

	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	-- L'elenco dei giocatori coprirebbe il tempo rimasto.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

	MapStreamer.createRoad()
	runRace(CarConfig.CARS[CarConfig.DEFAULT_CAR_ID])
end

return RaceController

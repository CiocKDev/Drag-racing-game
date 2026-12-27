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
-- Per quanto restano sullo schermo il semaforo e la rarità dopo la partenza.
local START_DISPLAY_SECONDS = 2

-- Provvisorio: dal punto 1.3 la fortuna viene estratta dal server.
local random = Random.new()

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
	local lightsAt = workspace:GetServerTimeNow() + RaceConfig.READY_SECONDS
	local greenAt = lightsAt + LIGHTS_SECONDS
	-- Una partenza mancata chiude la corsa in anticipo.
	local finishAt = greenAt + RaceConfig.DURATION_SECONDS
	local pressedAt: number? = nil
	local run: Types.Run? = nil
	local hasStarted = false
	local isStartDisplayed = true
	local isFinished = false
	local frameConnection: RBXScriptConnection

	local function startRun(startResult: Types.StartResult)
		InputController.setHandlers(nil, nil)
		pressedAt = nil
		run = RaceMath.newRun(carData, startResult)
		hasStarted = startResult.hasStarted
		UIController.showStartResult(startResult)
		if not hasStarted then
			finishAt = workspace:GetServerTimeNow() + RaceConfig.FAILED_START_SECONDS
		end
		if startResult.isBurned then
			CarRenderer.playBurnedStart(car)
		end
	end

	local function onPressed(inputAt: number)
		-- Chi preme prima della prima luce inizia a caricare quando si accende.
		pressedAt = math.max(inputAt, lightsAt)
		UIController.showMessage("")
	end

	local function onReleased(inputAt: number)
		if not pressedAt then
			return
		end
		if inputAt < lightsAt then
			-- Il semaforo non è ancora partito: questo click non conta.
			pressedAt = nil
			UIController.showMessage(Texts.RACE_READY)
		elseif inputAt < greenAt then
			startRun(RaceMath.getMissedStart())
		end
		-- Dopo il verde non conta: al prossimo fotogramma l'auto parte comunque.
	end

	-- Prima del verde controlla solo se il motore si brucia, al verde decide la partenza.
	local function updateStart(now: number)
		if pressedAt and pressedAt < greenAt then
			local holdSeconds = math.min(now, greenAt) - pressedAt
			UIController.setCharge(holdSeconds)
			if now >= greenAt or RaceMath.isEngineBurned(holdSeconds) then
				startRun(RaceMath.judgeStart(holdSeconds, random:NextNumber()))
			end
		elseif now >= greenAt then
			startRun(RaceMath.getMissedStart())
		end
	end

	local function onFrame()
		local now = workspace:GetServerTimeNow()
		local elapsedSeconds = now - greenAt

		if not run then
			updateStart(now)
		end

		if isStartDisplayed then
			UIController.setTrafficLight(
				RaceMath.getLitYellowCount(-elapsedSeconds),
				elapsedSeconds >= 0
			)
			if hasStarted and elapsedSeconds >= START_DISPLAY_SECONDS then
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
			if hasStarted then
				UIController.showMessage(Texts.RACE_FINISHED)
			else
				-- Il messaggio della partenza mancata resta: spiega gli 0 metri.
				UIController.setStartVisible(false)
				UIController.setTimeLeft(0)
				frameConnection:Disconnect()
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

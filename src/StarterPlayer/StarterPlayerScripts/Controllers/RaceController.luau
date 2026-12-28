--!strict
-- Conduce la corsa sul client: semaforo, partenza, cambi marcia e arresto.

local GuiService = game:GetService("GuiService")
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
-- Per quanto resta sullo schermo il semaforo dopo la partenza.
local LIGHTS_DISPLAY_SECONDS = 1.5
-- Per quanto la nuova rarità resta al centro dello schermo.
local RARITY_DISPLAY_SECONDS = 1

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
	local shownGear = 0
	-- Quando togliere la rarità dal centro; nil se non c'è.
	local hideRarityAt: number? = nil
	local isFinished = false
	local frameConnection: RBXScriptConnection

	local function onShiftPressed(inputAt: number)
		if run then
			RaceMath.shift(run, inputAt - greenAt, random:NextNumber())
		end
	end

	-- Mostra marcia e rarità quando cambiano, sia per un click sia per un cambio automatico.
	local function updateGear(currentRun: Types.Run, now: number, elapsedSeconds: number)
		if currentRun.gear ~= shownGear then
			shownGear = currentRun.gear
			UIController.setGear(shownGear, RaceMath.getGreenZone(currentRun))
			UIController.showRarity(currentRun.rarity)
			hideRarityAt = now + RARITY_DISPLAY_SECONDS
		elseif hideRarityAt and now >= hideRarityAt then
			hideRarityAt = nil
			UIController.showMessage("")
		end
		UIController.setRevs(RaceMath.getRevs(currentRun, elapsedSeconds))
	end

	local function startRun(startResult: Types.StartResult)
		InputController.setHandlers(if startResult.hasStarted then onShiftPressed else nil, nil)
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
			if hasStarted and elapsedSeconds >= LIGHTS_DISPLAY_SECONDS then
				isStartDisplayed = false
				UIController.setStartVisible(false)
			end
		end

		if run then
			RaceMath.advance(run, elapsedSeconds)
			CarRenderer.setDistance(car, RaceMath.getVisualDistance(run, elapsedSeconds))
			UIController.setDistance(run.distance)
			if hasStarted and not isFinished then
				updateGear(run, now, elapsedSeconds)
			end
		end
		UIController.setTimeLeft(
			math.clamp(RaceConfig.DURATION_SECONDS - elapsedSeconds, 0, RaceConfig.DURATION_SECONDS)
		)
		CameraController.follow(car)

		if not isFinished and now >= finishAt then
			isFinished = true
			InputController.setHandlers(nil, nil)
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

	-- Su telefono levetta e pulsante di salto ruberebbero i tocchi della corsa.
	GuiService.TouchControlsEnabled = false

	MapStreamer.createRoad()
	runRace(CarConfig.CARS[CarConfig.DEFAULT_CAR_ID])
end

return RaceController

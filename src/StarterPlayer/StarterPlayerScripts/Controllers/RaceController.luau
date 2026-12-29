--!strict
-- Conduce la corsa sul client: semaforo, partenza, cambi marcia, arresto e risultato.
-- Anima subito ciò che fa il giocatore; rarità e metri ufficiali arrivano dal server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local CameraController = require(script.Parent.CameraController)
local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local CarRenderer = require(script.Parent.CarRenderer)
local LobbyController = require(script.Parent.LobbyController)
local InputController = require(script.Parent.InputController)
local MapStreamer = require(script.Parent.MapStreamer)
local LuckConfig = require(ReplicatedStorage.Shared.LuckConfig)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local RacePrediction = require(ReplicatedStorage.Shared.RacePrediction)
local RaceRules = require(ReplicatedStorage.Shared.RaceRules)
local SoundController = require(script.Parent.SoundController)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)
local UIController = require(script.Parent.UIController)
local VFXController = require(script.Parent.VFXController)

local Remotes = ReplicatedStorage.Remotes

-- Per quanto resta sullo schermo il semaforo dopo la partenza.
local LIGHTS_DISPLAY_SECONDS = 1.5
-- Per quanto la nuova rarità resta al centro dello schermo.
local RARITY_DISPLAY_SECONDS = 1
-- In quanto tempo l'auto recupera la posizione corretta dopo una risposta del server.
local CORRECTION_SECONDS = 0.15
-- Ogni quanto cambia il numero che gira al momento fortuna: veloce all'inizio, lento alla fine.
local FAST_SPIN_SECONDS = 0.04
local SLOW_SPIN_SECONDS = 0.3

-- La corsa sullo schermo: riceve i messaggi del server che portano il suo id.
type ActiveRace = {
	id: number,
	onRaceStart: (greenAt: number) -> (),
	onClickResult: (clickNumber: number, rarity: number?) -> (),
	onLuckReveal: (luckResult: Types.LuckResult) -> (),
	onRaceResult: (result: Types.RacerResult) -> (),
	destroy: () -> (),
}

local activeRace: ActiveRace? = nil

local RaceController = {}

local function createRace(raceId: number, setup: Types.RacerSetup): ActiveRace
	local carData = UpgradeConfig.getUpgradedCar(CarConfig.CARS[setup.carId], setup.upgrades)
	local car = CarRenderer.create(carData, setup.lane, setup.paintId, setup.upgrades)
	CarRenderer.addDriver(car, Players.LocalPlayer)
	local bestDistance = setup.bestDistance
	MapStreamer.update(0)
	MapStreamer.setRecord(bestDistance)
	-- nil finché il server non comunica l'istante del verde.
	local greenAt: number? = nil
	local pressedAt: number? = nil
	local prediction: Types.Prediction? = nil
	local isStartDisplayed = true
	local shownGear = 0
	-- Inizio della zona verde sullo schermo; nil se non si cambia più.
	local shownZoneStart: number? = nil
	-- Marcia a cui si riferisce la rarità sullo schermo; 0 se non è ancora comparsa.
	local shownRarityGear = 0
	-- Com'è riuscita la partenza: si sente solo quando l'auto parte davvero.
	local startQuality: Types.ClickQuality = "Miss"
	-- Quando togliere la rarità dal centro; nil se non c'è.
	local hideRarityAt: number? = nil
	-- Rarità da cui è partito il numero che gira; nil se non sta girando.
	local spinFromRarity: number? = nil
	local nextSpinAt = 0
	local isLuckShown = false
	-- true se il cartello del record è già esploso, o se non c'è.
	local isRecordPassed = bestDistance <= 0
	-- Metri tra l'auto disegnata e quella calcolata: evita lo scatto quando risponde il server.
	local correction = 0
	-- Metri a cui l'auto è disegnata.
	local visualDistance = 0
	local isTimeUp = false
	local result: Types.RacerResult? = nil
	local frameConnection: RBXScriptConnection

	local function onShiftPressed(inputAt: number)
		if prediction and greenAt then
			local clickNumber = RacePrediction.click(prediction, inputAt - greenAt)
			if clickNumber then
				-- Il colpo è immediato: la rarità arriva dopo, con la risposta del server.
				local quality = prediction.run.lastShiftQuality
				SoundController.playShift(quality, prediction.run.rarity)
				VFXController.playShift(quality)
				CarRenderer.playShift(car, quality)
				UIController.playShift()
				Remotes.Click:FireServer(raceId, clickNumber, inputAt)
			end
		end
	end

	local function showStart(startResult: Types.StartResult)
		InputController.setHandlers(if startResult.hasStarted then onShiftPressed else nil, nil)
		UIController.showStartResult(startResult)
		if startResult.hasStarted then
			SoundController.playLaunch(startQuality)
			CarRenderer.playLaunch(car)
			VFXController.playShift(startQuality)
		elseif startResult.isBurned then
			SoundController.playBurned()
		else
			SoundController.stopEngine()
		end
		if startResult.isBurned then
			CarRenderer.playBurnedStart(car)
		end
	end

	local function startRun(startResult: Types.StartResult)
		pressedAt = nil
		prediction = RacePrediction.new(carData, startResult)
		showStart(startResult)
	end

	-- Manda la partenza al server e intanto la anima. La fortuna la mette il server: qui è 0.
	local function submitStart(startGreenAt: number, startPressedAt: number, releasedAt: number?)
		Remotes.Click:FireServer(raceId, 0, startPressedAt, releasedAt)
		startQuality = RaceMath.getStartQuality(startGreenAt - startPressedAt)
		startRun((RaceRules.judgeHold(startGreenAt, startPressedAt, releasedAt, 0)))
	end

	-- Chi preme prima della prima luce inizia a caricare quando si accende.
	local function getChargeStartAt(startGreenAt: number, startPressedAt: number): number
		return math.max(startPressedAt, RaceMath.getLightsAt(startGreenAt))
	end

	local function onPressed(inputAt: number)
		pressedAt = inputAt
		UIController.showMessage("")
	end

	local function onReleased(inputAt: number)
		if not pressedAt then
			return
		end
		if not greenAt or inputAt < RaceMath.getLightsAt(greenAt) then
			-- Il semaforo non è ancora partito: questo click non conta.
			pressedAt = nil
			UIController.showMessage(Texts.RACE_READY)
		elseif inputAt < greenAt then
			submitStart(greenAt, getChargeStartAt(greenAt, pressedAt), inputAt)
		end
		-- Dopo il verde non conta: al prossimo fotogramma l'auto parte comunque.
	end

	-- Prima del verde controlla solo se il motore si brucia, al verde decide la partenza.
	local function updateStart(startGreenAt: number, now: number)
		if pressedAt and pressedAt < startGreenAt then
			local chargeStartAt = getChargeStartAt(startGreenAt, pressedAt)
			local holdSeconds = math.min(now, startGreenAt) - chargeStartAt
			UIController.setCharge(holdSeconds)
			SoundController.setCharge(holdSeconds / RaceConfig.BURN_HOLD_SECONDS)
			if now >= startGreenAt or RaceMath.isEngineBurned(holdSeconds) then
				submitStart(startGreenAt, chargeStartAt, nil)
			end
		elseif now >= startGreenAt then
			-- Senza pressione non c'è nulla da mandare: il server se ne accorge da solo.
			startRun(RaceMath.getMissedStart())
		end
	end

	-- Dopo l'ultimo cambio il numero gira, rallenta verso la rarità definitiva e si ferma quando
	-- parte l'accelerazione. Finché il server non risponde gira e basta: copre il ritardo di rete.
	local function updateLuck(currentPrediction: Types.Prediction, now: number, elapsed: number)
		local run = currentPrediction.run
		local boost = run.luckBoost
		local luckResult = currentPrediction.luckResult
		if boost and luckResult and elapsed >= boost.startSeconds then
			if not isLuckShown then
				isLuckShown = true
				UIController.showLuck(luckResult)
				if LuckConfig.isRareEvent(luckResult.eventId) then
					-- Da qui la corsa conta solo per il record fortunato.
					UIController.setRecordMessageVisible(false)
				end
			end
			return
		end
		local fromRarity = spinFromRarity or run.rarity
		spinFromRarity = fromRarity
		if now < nextSpinAt then
			return
		end
		local progress = 0
		local rarity = fromRarity
		if boost and luckResult then
			local spinSeconds = boost.startSeconds - run.gearStartSeconds
			progress = math.clamp((elapsed - run.gearStartSeconds) / spinSeconds, 0, 1)
			rarity = fromRarity * (luckResult.rarity / fromRarity) ^ progress
		end
		-- Le cifre sono a caso, la grandezza no: così il numero si allunga poco alla volta.
		local spinningRarity = rarity * (0.3 + 2 * math.random())
		UIController.showSpinningRarity(
			math.clamp(spinningRarity, RaceConfig.MIN_RARITY, RaceConfig.MAX_CLICK_RARITY)
		)
		nextSpinAt = now
			+ FAST_SPIN_SECONDS
			+ (SLOW_SPIN_SECONDS - FAST_SPIN_SECONDS) * progress ^ 2
	end

	-- Mostra marcia e rarità quando cambiano, sia per un click sia per un cambio automatico.
	-- La marcia cambia subito, la rarità solo quando è quella ufficiale.
	local function updateGear(currentPrediction: Types.Prediction, now: number, elapsed: number)
		local run = currentPrediction.run
		-- Se il server rifiuta un click la zona verde può cambiare anche nella stessa marcia.
		local zoneStart, zoneEnd = RaceMath.getGreenZone(run)
		if run.gear ~= shownGear then
			if RaceMath.canShift(run) then
				SoundController.enterGear()
			else
				SoundController.enterFinalGear()
			end
		end
		if run.gear ~= shownGear or zoneStart ~= shownZoneStart then
			shownGear = run.gear
			shownZoneStart = zoneStart
			UIController.setGear(shownGear, zoneStart, zoneEnd)
		end
		local revs = RaceMath.getRevs(run, elapsed)
		UIController.setRevs(revs)
		if not RaceMath.canShift(run) then
			local rise = RaceMath.getFinalRise(elapsed - run.gearStartSeconds)
			SoundController.setFinalRise(run.finalStartRevs or 0, rise)
			updateLuck(currentPrediction, now, elapsed)
			return
		end
		SoundController.setRevs(revs)
		if spinFromRarity then
			-- Il server ha rifiutato l'ultimo click: si torna alla marcia di prima.
			spinFromRarity = nil
			hideRarityAt = now
		end
		if run.gear ~= shownRarityGear and RacePrediction.isConfirmed(currentPrediction) then
			shownRarityGear = run.gear
			UIController.showRarity(run.rarity)
			hideRarityAt = now + RARITY_DISPLAY_SECONDS
		elseif hideRarityAt and now >= hideRarityAt then
			hideRarityAt = nil
			UIController.showMessage("")
		end
	end

	-- distance sono i metri che contano, senza la frenata: chi si ferma prima del cartello e ci scivola
	-- sotto non ha battuto il record.
	local function updateRecord(currentPrediction: Types.Prediction, distance: number)
		if isRecordPassed or distance <= bestDistance then
			return
		end
		isRecordPassed = true
		MapStreamer.setRecord(0)
		VFXController.playConfetti()
		SoundController.playRecord()
		local luckResult = currentPrediction.luckResult
		-- Un evento raro ancora da rivelare non va anticipato.
		if not (isLuckShown and luckResult and LuckConfig.isRareEvent(luckResult.eventId)) then
			UIController.setRecordMessageVisible(true)
		end
	end

	local function updateRun(
		currentPrediction: Types.Prediction,
		now: number,
		elapsedSeconds: number,
		frameSeconds: number
	)
		local run = currentPrediction.run
		RaceMath.advance(run, elapsedSeconds)
		correction *= math.exp(-frameSeconds / CORRECTION_SECONDS)
		visualDistance = RaceMath.getVisualDistance(run, elapsedSeconds) + correction
		MapStreamer.update(visualDistance)
		local finishSeconds = RaceMath.getFinishSeconds(run)
		local raceDistance =
			RaceMath.getVisualDistance(run, math.min(elapsedSeconds, finishSeconds))
		UIController.setDistance(math.max(raceDistance + correction, 0))
		if not run.hasStarted or isTimeUp then
			return
		end
		updateGear(currentPrediction, now, elapsedSeconds)
		updateRecord(currentPrediction, raceDistance)
		if elapsedSeconds >= finishSeconds then
			isTimeUp = true
			InputController.setHandlers(nil, nil)
			UIController.showMessage(Texts.RACE_FINISHED)
			SoundController.stopEngine()
		end
	end

	local function onFrame(frameSeconds: number)
		if not greenAt then
			CarRenderer.update(car, visualDistance, frameSeconds)
			CameraController.follow(CarRenderer.getRoadPosition(car))
			return
		end
		local now = workspace:GetServerTimeNow()
		local elapsedSeconds = now - greenAt

		if not prediction then
			updateStart(greenAt, now)
		end
		if isStartDisplayed then
			UIController.setTrafficLight(
				RaceMath.getLitYellowCount(-elapsedSeconds),
				elapsedSeconds >= 0
			)
			if elapsedSeconds >= LIGHTS_DISPLAY_SECONDS then
				isStartDisplayed = false
				UIController.setStartVisible(false)
			end
		end
		if prediction then
			updateRun(prediction, now, elapsedSeconds, frameSeconds)
		end
		CarRenderer.update(car, visualDistance, frameSeconds)
		-- Dopo aver spostato l'auto: negli eventi rari un fotogramma vale decine di metri.
		CameraController.follow(CarRenderer.getRoadPosition(car))
		VFXController.updateCamera(frameSeconds)
		UIController.updateBounces(frameSeconds)
		UIController.setTimeLeft(
			math.clamp(RaceConfig.DURATION_SECONDS - elapsedSeconds, 0, RaceConfig.DURATION_SECONDS)
		)

		-- Dopo il risultato resta solo da finire la frenata.
		local stopSeconds = RaceConfig.DURATION_SECONDS + RaceConfig.BRAKE_SECONDS
		if prediction then
			stopSeconds = math.max(stopSeconds, RaceMath.getFinishSeconds(prediction.run))
		end
		local hasStopped = elapsedSeconds >= stopSeconds
		if result and (hasStopped or not result.rarity) then
			frameConnection:Disconnect()
		end
	end

	local function onClickResult(clickNumber: number, rarity: number?)
		local startGreenAt = greenAt
		if not prediction or not startGreenAt then
			return
		end
		local elapsedSeconds = workspace:GetServerTimeNow() - startGreenAt
		local hadStarted = prediction.run.hasStarted
		RaceMath.advance(prediction.run, elapsedSeconds)
		local shownDistance = RaceMath.getVisualDistance(prediction.run, elapsedSeconds)
		if clickNumber == 0 then
			RacePrediction.confirmStart(prediction, rarity, elapsedSeconds)
		else
			RacePrediction.confirmClick(prediction, clickNumber, rarity, elapsedSeconds)
		end
		correction += shownDistance - RaceMath.getVisualDistance(prediction.run, elapsedSeconds)
		if prediction.run.hasStarted ~= hadStarted then
			showStart(prediction.startResult)
		end
	end

	local function onLuckReveal(luckResult: Types.LuckResult)
		local startGreenAt = greenAt
		if not prediction or not startGreenAt then
			return
		end
		local elapsedSeconds = workspace:GetServerTimeNow() - startGreenAt
		RaceMath.advance(prediction.run, elapsedSeconds)
		local shownDistance = RaceMath.getVisualDistance(prediction.run, elapsedSeconds)
		RacePrediction.revealLuck(prediction, luckResult, elapsedSeconds)
		correction += shownDistance - RaceMath.getVisualDistance(prediction.run, elapsedSeconds)
	end

	local function onRaceResult(raceResult: Types.RacerResult)
		result = raceResult
		InputController.setHandlers(nil, nil)
		local title = Texts.RACE_FINISHED
		if prediction then
			local startResult = prediction.startResult
			if not raceResult.rarity then
				title = if startResult.isBurned then Texts.BURNED_START else Texts.MISSED_START
			end
			RaceMath.advance(prediction.run, RaceConfig.DURATION_SECONDS)
			local run = prediction.run
			local distance = RaceMath.getVisualDistance(run, RaceMath.getFinishSeconds(run))
			if math.abs(distance - raceResult.distance) > 0.01 then
				warn(
					`Corsa {raceId}: metri diversi, client {distance}, server {raceResult.distance}`
				)
			end
		end
		UIController.showResult(title, raceResult)
	end

	UIController.showRace()
	UIController.setRecord(bestDistance)
	SoundController.startEngine(carData)
	InputController.setHandlers(onPressed, onReleased)
	frameConnection = RunService.PreRender:Connect(onFrame)

	return {
		id = raceId,
		onRaceStart = function(startGreenAt: number)
			greenAt = startGreenAt
		end,
		onClickResult = onClickResult,
		onLuckReveal = onLuckReveal,
		onRaceResult = onRaceResult,
		destroy = function()
			InputController.setHandlers(nil, nil)
			frameConnection:Disconnect()
			SoundController.stopEngine()
			VFXController.reset()
			CarRenderer.destroy(car)
		end,
	}
end

-- Toglie la corsa dallo schermo. Restituisce false se non ce n'era una.
function RaceController.stopRace(): boolean
	if not activeRace then
		return false
	end
	activeRace.destroy()
	activeRace = nil
	return true
end

local function onRaceSetup(raceId: number, setups: { Types.RacerSetup })
	RaceController.stopRace()
	for _, setup in setups do
		if setup.userId == Players.LocalPlayer.UserId then
			LobbyController.leave()
			activeRace = createRace(raceId, setup)
			Remotes.RaceReady:FireServer(raceId)
		end
	end
end

local function onRaceStart(raceId: number, greenAt: number)
	if activeRace and activeRace.id == raceId then
		activeRace.onRaceStart(greenAt)
	end
end

-- L'istante del click serve per animare gli avversari, che arrivano con la fase 3.
local function onClickResult(
	raceId: number,
	userId: number,
	clickNumber: number,
	_clickedAt: number,
	rarity: number?
)
	if activeRace and activeRace.id == raceId and userId == Players.LocalPlayer.UserId then
		activeRace.onClickResult(clickNumber, rarity)
	end
end

local function onLuckReveal(raceId: number, userId: number, luckResult: Types.LuckResult)
	if activeRace and activeRace.id == raceId and userId == Players.LocalPlayer.UserId then
		activeRace.onLuckReveal(luckResult)
	end
end

local function onRaceResult(raceId: number, results: { Types.RacerResult })
	if not activeRace or activeRace.id ~= raceId then
		return
	end
	for _, result in results do
		if result.userId == Players.LocalPlayer.UserId then
			activeRace.onRaceResult(result)
		end
	end
end

local function requestRace(mode: Types.RaceMode)
	Remotes.JoinQueue:FireServer(mode)
end

local function goToLobby()
	RaceController.stopRace()
	MapStreamer.update(0)
	MapStreamer.setRecord(0)
	LobbyController.enter()
end

function RaceController.start()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	-- L'elenco dei giocatori coprirebbe il tempo rimasto.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

	Remotes.RaceSetup.OnClientEvent:Connect(onRaceSetup)
	Remotes.RaceStart.OnClientEvent:Connect(onRaceStart)
	Remotes.ClickResult.OnClientEvent:Connect(onClickResult)
	Remotes.LuckReveal.OnClientEvent:Connect(onLuckReveal)
	Remotes.RaceResult.OnClientEvent:Connect(onRaceResult)
	UIController.setReplayHandler(function()
		requestRace("Solo")
	end)
	UIController.setLobbyHandler(goToLobby)
	LobbyController.setPlayHandler(requestRace)
	goToLobby()
end

return RaceController

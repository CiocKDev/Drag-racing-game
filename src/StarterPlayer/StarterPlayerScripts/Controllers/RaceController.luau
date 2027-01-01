--!strict
-- Conduce la corsa sul client: semaforo, partenza, cambi marcia, arresto e risultato.
-- Anima subito ciò che fa il giocatore; rarità, metri ufficiali e click degli avversari arrivano dal
-- server.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")

local CameraController = require(script.Parent.CameraController)
local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local CarRenderer = require(script.Parent.CarRenderer)
local CosmicTunnel = require(script.Parent.CosmicTunnel)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local LobbyController = require(script.Parent.LobbyController)
local FriendsController = require(script.Parent.FriendsController)
local InputController = require(script.Parent.InputController)
local MapStreamer = require(script.Parent.MapStreamer)
local OpponentCar = require(script.Parent.OpponentCar)
local LuckConfig = require(ReplicatedStorage.Shared.LuckConfig)
local LuckMotion = require(ReplicatedStorage.Shared.LuckMotion)
local LuckShow = require(script.Parent.LuckShow)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local RacePrediction = require(ReplicatedStorage.Shared.RacePrediction)
local RaceRules = require(ReplicatedStorage.Shared.RaceRules)
local SpectacleMotion = require(ReplicatedStorage.Shared.SpectacleMotion)
local SoundController = require(script.Parent.SoundController)
local Texts = require(ReplicatedStorage.Shared.Texts)
local TravelMotion = require(ReplicatedStorage.Shared.TravelMotion)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)
local UIController = require(script.Parent.UIController)
local VFXController = require(script.Parent.VFXController)
local ZoneAtmosphere = require(script.Parent.ZoneAtmosphere)

local Remotes = ReplicatedStorage.Remotes

-- Per quanto resta sullo schermo il semaforo dopo la partenza.
local LIGHTS_DISPLAY_SECONDS = 1.5
-- Per quanto la nuova rarità resta al centro dello schermo.
local RARITY_DISPLAY_SECONDS = 1
-- In quanto tempo l'auto recupera la posizione corretta dopo una risposta del server.
local CORRECTION_SECONDS = 0.15
-- Chi non parte: in quanto tempo la telecamera passa sull'auto dell'avversario.
local WATCH_TRANSITION_SECONDS = 1 -- provvisorio
-- In quanto tempo si sente un cambio di velocità: niente sbalzi quando risponde il server.
local SPEED_SMOOTH_SECONDS = 0.1 -- provvisorio
-- Quanto si continua ad animare dopo che le auto sono ferme e c'è il risultato: la festa di chi vince.
local AFTER_STOP_SECONDS = SpectacleMotion.VICTORY_SECONDS + 0.5
-- Per quanto si legge che un avversario è uscito.
local LEFT_MESSAGE_SECONDS = 2 -- provvisorio
-- Il lampo che copre un salto della telecamera.
local CUT_COLOR = Color3.new(1, 1, 1)

-- La corsa sullo schermo: riceve i messaggi del server che portano il suo id.
type ActiveRace = {
	id: number,
	onRaceStart: (greenAt: number) -> (),
	onClickResult: (
		userId: number,
		clickNumber: number,
		clickedAt: number,
		rarity: number?,
		isBurned: boolean
	) -> (),
	onLuckReveal: (userId: number, luckResult: Types.LuckResult) -> (),
	onRaceResult: (results: { Types.RacerResult }) -> (),
	destroy: () -> (),
}

local activeRace: ActiveRace? = nil
-- La modalità dell'ultima gara: è quella che RIGIOCA ripete.
local lastMode: Types.RaceMode = "Solo"
-- La coda in cui si aspetta; nil se non si è in coda.
local waitingMode: Types.RaceMode? = nil
-- Distingue l'ultima notizia sulla coda dalle precedenti.
local queueUpdateNumber = 0
-- La gara tra amici aperta in cui siamo o siamo invitati; nil se nessuna.
local privateRaceId: number? = nil

local RaceController = {}

local function createRace(
	raceId: number,
	setup: Types.RacerSetup,
	setups: { Types.RacerSetup },
	mode: Types.RaceMode
): ActiveRace
	local carData = UpgradeConfig.getUpgradedCar(CarConfig.CARS[setup.carId], setup.upgrades)
	local car = CarRenderer.create(carData, setup.lane, setup.paintId, setup.upgrades)
	CarRenderer.addDriver(car, Players.LocalPlayer)
	local luckShow = LuckShow.create(car, carData, true)
	-- Per la classifica: chi esce non si trova più tra i giocatori.
	local names: { [number]: string } = {}
	local opponents: { OpponentCar.Opponent } = {}
	local opponentIds: { number } = {}
	for _, racerSetup in setups do
		names[racerSetup.userId] = racerSetup.name
		if racerSetup ~= setup then
			table.insert(opponents, OpponentCar.create(racerSetup))
			table.insert(opponentIds, racerSetup.userId)
		end
	end
	-- Da 0 a 1: quanto la telecamera è passata sull'avversario.
	local watchProgress = 0
	local isWatchChoiceShown = false
	-- L'avversario di cui è scritto il nome: se esce si passa a un altro.
	local shownWatchedId: number? = nil
	-- L'avversario di cui si guarda l'evento molto raro; nil se nessuno.
	local travelOpponent: OpponentCar.Opponent? = nil
	-- true mentre ciò che si guarda è nel tunnel del Portale Cosmico.
	local isInTunnel = false
	-- Rimbalzi di cui si è già sentito il colpo, e se è già partita la seconda spinta.
	local bounceCount = 0
	local isTravelHeard = false
	-- true se la telecamera è appena saltata altrove: la velocità non va misurata.
	local hasCut = false
	local bestDistance = setup.bestDistance

	-- Che cosa serve alla telecamera.
	local function getCameraView(
		elapsedSeconds: number?,
		roadPosition: Vector3,
		speed: number,
		run: Types.Run?,
		timeline: Types.LuckTimeline?
	): CameraController.RaceView
		local closeShare, hoodShare = LuckMotion.getCameraShares(timeline, elapsedSeconds or 0)
		local carPositions = { CarRenderer.getRoadPosition(car) }
		for _, opponent in opponents do
			table.insert(carPositions, CarRenderer.getRoadPosition(opponent.car))
		end
		return {
			elapsedSeconds = elapsedSeconds,
			run = run,
			roadPosition = roadPosition,
			speed = speed,
			carPositions = carPositions,
			closeShare = closeShare,
			hoodShare = hoodShare,
			pose = TravelMotion.getCarPose(timeline, elapsedSeconds or 0),
		}
	end

	MapStreamer.update(0)
	MapStreamer.setRecord(bestDistance)
	-- nil finché il server non comunica l'istante del verde.
	local greenAt: number? = nil
	local pressedAt: number? = nil
	local prediction: Types.Prediction? = nil
	local isStartDisplayed = true
	local shownGear = 0
	-- Marcia inserita con un click, di cui si sono già visti gli effetti.
	local clickedGear = 0
	-- Inizio della zona verde sullo schermo; nil se non si cambia più.
	local shownZoneStart: number? = nil
	-- Marcia a cui si riferisce la rarità sullo schermo; 0 se non è ancora comparsa.
	local shownRarityGear = 0
	-- Com'è riuscita la partenza: si sente solo quando l'auto parte davvero.
	local startQuality: Types.ClickQuality = "Miss"
	-- Quando togliere la rarità dal centro; nil se non c'è.
	local hideRarityAt: number? = nil
	-- true mentre il numero gira sopra l'auto, e quante cifre aveva.
	local isSpinning = false
	local shownDigitCount = 0
	-- true se si legge la rarità definitiva, e se è partito l'evento.
	local isLuckShown = false
	local isEventStarted = false
	-- Il rallentatore del momento fortuna: riguarda solo ciò che si vede.
	local slowMotion: Types.SlowMotion = { anchor = nil, lag = 0 }
	local hold = 0
	-- true se il cartello del record è già esploso, o se non c'è.
	local isRecordPassed = bestDistance <= 0
	-- Metri tra l'auto disegnata e quella calcolata: evita lo scatto quando risponde il server.
	local correction = 0
	-- Metri a cui l'auto è disegnata.
	local visualDistance = 0
	local isTimeUp = false
	local hasBraked = false
	-- Velocità di ciò che si guarda, in metri al secondo, e dov'era al fotogramma prima.
	local viewSpeed = 0
	local lastViewDistance = 0
	-- Secondi da quando tutto è fermo e c'è il risultato; nil finché non lo è.
	local settledSeconds: number? = nil
	-- L'auto che fa festa; nil se nessuno ha vinto.
	local winnerCar: Model? = nil
	local result: Types.RacerResult? = nil
	local frameConnection: RBXScriptConnection
	local leaveConnection: RBXScriptConnection

	local function getOwnTimeline(): Types.LuckTimeline?
		return if prediction
			then LuckMotion.getTimeline(prediction.run, prediction.luckResult)
			else nil
	end

	local function onShiftPressed(inputAt: number)
		if prediction and greenAt then
			local clickNumber = RacePrediction.click(prediction, inputAt - greenAt)
			if clickNumber then
				-- Il colpo è immediato: la rarità arriva dopo, con la risposta del server.
				local quality = prediction.run.lastShiftQuality
				SoundController.playShift(quality, prediction.run.rarity)
				VFXController.playShift(quality)
				CarRenderer.playShift(car, quality, prediction.run.lastShiftCloseness)
				clickedGear = prediction.run.gear
				UIController.playShift(quality)
				Remotes.Click:FireServer(raceId, clickNumber, inputAt)
			end
		end
	end

	local function showStart(startResult: Types.StartResult)
		InputController.setHandlers(if startResult.hasStarted then onShiftPressed else nil, nil)
		UIController.showStartResult(startResult, startQuality)
		if startResult.hasStarted then
			SoundController.playLaunch(startQuality)
			CarRenderer.playLaunch(car, startQuality)
			VFXController.playShift(startQuality)
		elseif startResult.isBurned then
			SoundController.playBurned()
		else
			SoundController.stopEngine()
			CarRenderer.stopEngine(car)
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
			CarRenderer.setEngineLoad(car, holdSeconds / RaceConfig.BURN_HOLD_SECONDS)
			if now >= startGreenAt or RaceMath.isEngineBurned(holdSeconds) then
				submitStart(startGreenAt, chargeStartAt, nil)
			end
		elseif now >= startGreenAt then
			-- Senza pressione non c'è nulla da mandare: il server se ne accorge da solo.
			startRun(RaceMath.getMissedStart())
		end
	end

	-- Dopo l'ultimo cambio il numero gira sopra l'auto (LuckShow) e si ferma sulla rarità definitiva; poi
	-- parte l'evento. Finché il server non risponde gira e basta: copre il ritardo di rete.
	local function updateLuck(currentPrediction: Types.Prediction, elapsed: number)
		if not isSpinning then
			isSpinning = true
			hideRarityAt = nil
			UIController.showMessage("")
		end
		local luckResult = currentPrediction.luckResult
		local timeline = LuckMotion.getTimeline(currentPrediction.run, luckResult)
		if not timeline or not luckResult then
			return
		end
		if not isLuckShown and elapsed >= timeline.landSeconds then
			isLuckShown = true
			UIController.showLuck(luckResult.rarity)
			CarRenderer.setRarity(car, luckResult.rarity)
			if LuckConfig.isRareEvent(luckResult.eventId) then
				-- Da qui la corsa conta solo per il record fortunato.
				UIController.setRecordMessageVisible(false)
			end
		end
		if not isEventStarted and elapsed >= timeline.sceneStartSeconds then
			isEventStarted = true
			SoundController.playEvent(luckResult.eventId)
			VFXController.playLuck(luckResult.eventId)
			if TravelMotion.hasTravel(timeline) then
				UIController.hideRevs()
			end
		end
	end

	-- Mostra marcia e rarità quando cambiano, sia per un click sia per un cambio automatico.
	-- La marcia cambia subito, la rarità solo quando è quella ufficiale.
	local function updateGear(currentPrediction: Types.Prediction, now: number, elapsed: number)
		local run = currentPrediction.run
		-- Se il server rifiuta un click la zona verde può cambiare anche nella stessa marcia.
		local zoneStart, zoneEnd = RaceMath.getGreenZone(run)
		if run.gear ~= shownGear then
			if shownGear > 0 and run.gear > shownGear and run.gear ~= clickedGear then
				-- Cambio automatico: nessuno ha cliccato, ma è comunque sbagliato.
				UIController.playShift(run.lastShiftQuality)
				VFXController.playShift(run.lastShiftQuality)
				CarRenderer.playShift(car, run.lastShiftQuality, run.lastShiftCloseness)
			end
			clickedGear = 0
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
			updateLuck(currentPrediction, elapsed)
			return
		end
		SoundController.setRevs(revs)
		if isSpinning then
			-- Il server ha rifiutato l'ultimo click: si torna alla marcia di prima.
			isSpinning = false
			hideRarityAt = now
		end
		if run.gear ~= shownRarityGear and RacePrediction.isConfirmed(currentPrediction) then
			shownRarityGear = run.gear
			UIController.showRarity(run.rarity)
			CarRenderer.setRarity(car, run.rarity)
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
		local timeline = getOwnTimeline()
		local distance = TravelMotion.getDistance(run, timeline, elapsedSeconds) + correction
		local shownDistance, missing = LuckMotion.slowDown(slowMotion, distance, hold)
		visualDistance = shownDistance
		correction += missing
		local finishSeconds = RaceMath.getFinishSeconds(run)
		-- Con il rallentatore il contatore segue l'auto che si vede; allo scadere sono i metri ufficiali.
		local raceDistance = TravelMotion.getDistance(
			run,
			timeline,
			math.min(elapsedSeconds, finishSeconds)
		) - slowMotion.lag
		UIController.setDistance(math.max(raceDistance + correction, 0))
		if not run.hasStarted then
			return
		end
		if not hasBraked and elapsedSeconds >= RaceMath.getParachuteSeconds(run) then
			hasBraked = true
			CarRenderer.playFinish(car)
		end
		if isTimeUp then
			return
		end
		updateGear(currentPrediction, now, elapsedSeconds)
		updateRecord(currentPrediction, raceDistance)
		if elapsedSeconds >= finishSeconds then
			isTimeUp = true
			InputController.setHandlers(nil, nil)
			UIController.playFinish()
			SoundController.playFinish()
			-- Se intanto si guarda la scena di un avversario, messaggio e suono sono i suoi.
			if not travelOpponent then
				UIController.showMessage(Texts.RACE_FINISHED)
				SoundController.fadeEvent()
			end
			SoundController.stopEngine()
		end
	end

	-- L'avversario da guardare: solo dopo il verde, se la propria auto non è partita e la sua sì.
	local function getWatchedOpponent(elapsedSeconds: number): OpponentCar.Opponent?
		if elapsedSeconds < 0 or not prediction or prediction.run.hasStarted then
			return nil
		end
		for _, opponent in opponents do
			if OpponentCar.hasStarted(opponent) then
				return opponent
			end
		end
		return nil
	end

	-- Il momento fortuna di ciò che si guarda: la propria auto o, per chi non è partito, l'avversario.
	local function getViewedTimeline(elapsedSeconds: number): Types.LuckTimeline?
		local watched = travelOpponent or getWatchedOpponent(elapsedSeconds)
		return if watched then OpponentCar.getLuckTimeline(watched) else getOwnTimeline()
	end

	-- Passa alla scena di un avversario, o torna alla propria corsa con nil.
	local function setTravelOpponent(opponent: OpponentCar.Opponent?)
		travelOpponent = opponent
		hasCut = true
		isInTunnel = false
		-- I rimbalzi già fatti non si sentono: dal prossimo fotogramma è il conto giusto.
		bounceCount = math.huge
		isTravelHeard = false
		CosmicTunnel.hide()
		UIController.playCut(CUT_COLOR)
		local luckResult = opponent and opponent.prediction and opponent.prediction.luckResult
		if opponent and luckResult then
			UIController.showMessage(Texts.formatWatchingEvent(opponent.name, luckResult.eventId))
			SoundController.playEvent(luckResult.eventId)
			VFXController.playLuck(luckResult.eventId)
			return
		end
		SoundController.fadeEvent()
		if not result then
			shownWatchedId = nil
			UIController.showMessage(if isTimeUp then Texts.RACE_FINISHED else "")
		end
	end

	-- Gli eventi molto rari degli altri si guardano, ma solo quando la propria corsa non chiede più niente.
	local function updateTravelOpponent(elapsedSeconds: number)
		local current = travelOpponent
		if current then
			local timeline = OpponentCar.getLuckTimeline(current)
			if TravelMotion.isWorthWatching(timeline, elapsedSeconds, true) then
				return
			end
		end
		local run = if prediction then prediction.run else nil
		if TravelMotion.canWatchOther(run, getOwnTimeline(), elapsedSeconds) then
			for _, opponent in opponents do
				local timeline = OpponentCar.getLuckTimeline(opponent)
				if TravelMotion.isWorthWatching(timeline, elapsedSeconds, false) then
					setTravelOpponent(opponent)
					return
				end
			end
		end
		if current then
			setTravelOpponent(nil)
		end
	end

	-- Il tunnel del Portale Cosmico attorno a ciò che si guarda, e i colpi del razzo sull'asfalto.
	local function updateTravel(
		timeline: Types.LuckTimeline?,
		elapsedSeconds: number,
		viewPosition: Vector3,
		viewDistance: number
	)
		local isTravelling = TravelMotion.isTravelling(timeline, elapsedSeconds)
		local isNowInTunnel = false
		if timeline and isTravelling then
			if not isTravelHeard then
				-- La scena dura più del suono: si riparte con l'inseguimento.
				isTravelHeard = true
				SoundController.replayEvent()
			end
			-- Con meno movimento l'auto resta sulla strada e il tunnel non c'è.
			if timeline.look == "Portal" and not GuiService.ReducedMotionEnabled then
				isNowInTunnel = true
				CosmicTunnel.update(
					viewPosition,
					viewDistance,
					TravelMotion.getTravelShare(timeline, elapsedSeconds),
					elapsedSeconds - timeline.travelStartSeconds,
					timeline.travelEndSeconds - timeline.travelStartSeconds
				)
			end
		end
		if isNowInTunnel ~= isInTunnel then
			isInTunnel = isNowInTunnel
			hasCut = true
			UIController.playCut(CUT_COLOR)
			if not isInTunnel then
				CosmicTunnel.hide()
			end
		end
		local newBounceCount = TravelMotion.getBounceCount(timeline, elapsedSeconds)
		if newBounceCount > bounceCount then
			VFXController.playBounce()
			SoundController.playBounce()
		end
		bounceCount = newBounceCount
	end

	-- Dopo la telecamera: il cartello del numero si regola sulla sua distanza.
	local function updateLuckShows(elapsedSeconds: number)
		if prediction then
			LuckShow.update(
				luckShow,
				LuckMotion.getTimeline(prediction.run, prediction.luckResult),
				prediction.luckResult,
				elapsedSeconds
			)
			local digitCount = LuckShow.getDigitCount(luckShow)
			if digitCount > shownDigitCount and shownDigitCount > 0 then
				SoundController.playDigit(digitCount)
			end
			shownDigitCount = digitCount
		end
		for _, opponent in opponents do
			OpponentCar.updateLuck(opponent, elapsedSeconds)
		end
	end

	-- Strada e telecamera: seguono la propria auto o, per chi non è partito, quella dell'avversario.
	local function updateView(elapsedSeconds: number, frameSeconds: number)
		local viewPosition = CarRenderer.getRoadPosition(car)
		local viewDistance = visualDistance
		local watched = getWatchedOpponent(elapsedSeconds)
		if travelOpponent then
			viewPosition = CarRenderer.getRoadPosition(travelOpponent.car)
			viewDistance = travelOpponent.visualDistance
		elseif watched then
			watchProgress = math.min(watchProgress + frameSeconds / WATCH_TRANSITION_SECONDS, 1)
			local share = watchProgress ^ 2 * (3 - 2 * watchProgress)
			viewPosition = viewPosition:Lerp(CarRenderer.getRoadPosition(watched.car), share)
			viewDistance += (watched.visualDistance - viewDistance) * share
			UIController.setDistance(math.max(viewDistance, 0))
			if
				not isWatchChoiceShown
				and not result
				and elapsedSeconds >= RaceConfig.FAILED_START_WATCH_SECONDS
			then
				isWatchChoiceShown = true
				UIController.showWatchChoice()
			end
			if isWatchChoiceShown and not result and shownWatchedId ~= watched.userId then
				shownWatchedId = watched.userId
				UIController.showMessage(Texts.formatWatching(watched.name))
			end
		end
		local timeline = getViewedTimeline(elapsedSeconds)
		updateTravel(timeline, elapsedSeconds, viewPosition, viewDistance)
		if hasCut then
			hasCut = false
			viewSpeed = 0
		elseif frameSeconds > 0 then
			local speed = math.abs(viewDistance - lastViewDistance) / frameSeconds
			viewSpeed += (speed - viewSpeed) * (1 - math.exp(-frameSeconds / SPEED_SMOOTH_SECONDS))
		end
		lastViewDistance = viewDistance
		local lift = TravelMotion.getCarPose(timeline, elapsedSeconds).lift
		VFXController.setView(viewPosition + Vector3.new(0, lift, 0), viewSpeed)
		ZoneAtmosphere.setLuckSky(
			if timeline then timeline.sky else nil,
			TravelMotion.getSkyShare(timeline, elapsedSeconds)
		)
		SoundController.setMusicStopped(TravelMotion.isMusicStopped(timeline, elapsedSeconds))
		local arrivalDistance = if timeline and isInTunnel
			then TravelMotion.getLandingDistance(timeline)
			else nil
		local enteredZone = MapStreamer.update(viewDistance, viewSpeed, arrivalDistance)
		if enteredZone then
			-- Nel viaggio se ne attraversano molti di fila: i nomi sì, i lampi no, darebbero fastidio agli occhi.
			UIController.showZoneName(
				enteredZone,
				not TravelMotion.isTravelling(timeline, elapsedSeconds)
			)
			if not isInTunnel then
				VFXController.playPortal()
			end
		end
		local viewedPrediction = if travelOpponent then travelOpponent.prediction else prediction
		CameraController.updateRace(
			getCameraView(
				elapsedSeconds,
				viewPosition,
				viewSpeed,
				if viewedPrediction then viewedPrediction.run else nil,
				timeline
			)
		)
	end

	local function updateOpponents(elapsedSeconds: number?, frameSeconds: number)
		for _, opponent in opponents do
			local opponentHold = hold
			if elapsedSeconds and opponent == travelOpponent then
				local timeline = OpponentCar.getLuckTimeline(opponent)
				opponentHold = LuckMotion.getHold(timeline, elapsedSeconds)
			end
			OpponentCar.update(opponent, elapsedSeconds, opponentHold, frameSeconds)
			UIController.setOpponentDistance(opponent.userId, opponent.visualDistance)
		end
	end

	-- Solo finché si corre: chi supera un'auto che sta già frenando non ha superato nessuno.
	local function updateOvertakes()
		if not prediction or not prediction.run.hasStarted or isTimeUp then
			return
		end
		for _, opponent in opponents do
			local wasAhead = opponent.isAhead
			opponent.isAhead =
				FeedbackMath.isOpponentAhead(wasAhead, opponent.visualDistance - visualDistance)
			if wasAhead and not opponent.isAhead then
				local opponentX = CarRenderer.getRoadPosition(opponent.car).X
				local side = math.sign(opponentX - CarRenderer.getRoadPosition(car).X)
				UIController.playOvertake(opponent.name, side)
				VFXController.playOvertake(side)
			end
		end
	end

	local function celebrate()
		if winnerCar then
			CarRenderer.playVictory(winnerCar)
		end
		if winnerCar == car then
			VFXController.playVictory()
		end
	end

	local function haveOpponentsStopped(elapsedSeconds: number): boolean
		for _, opponent in opponents do
			if not OpponentCar.hasStopped(opponent, elapsedSeconds) then
				return false
			end
		end
		return true
	end

	local function onFrame(frameSeconds: number)
		if not greenAt then
			CarRenderer.update(car, visualDistance, frameSeconds)
			updateOpponents(nil, frameSeconds)
			local roadPosition = CarRenderer.getRoadPosition(car)
			CameraController.updateRace(getCameraView(nil, roadPosition, 0, nil, nil))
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
		updateTravelOpponent(elapsedSeconds)
		-- La scena di un avversario non rallenta la propria corsa.
		local heldTimeline = if travelOpponent
			then getOwnTimeline()
			else getViewedTimeline(elapsedSeconds)
		hold = LuckMotion.getHold(heldTimeline, elapsedSeconds)
		if prediction then
			updateRun(prediction, now, elapsedSeconds, frameSeconds)
		end
		CarRenderer.update(car, visualDistance, frameSeconds)
		updateOpponents(elapsedSeconds, frameSeconds)
		updateOvertakes()
		-- Dopo aver spostato le auto: negli eventi rari un fotogramma vale decine di metri.
		updateView(elapsedSeconds, frameSeconds)
		updateLuckShows(elapsedSeconds)
		VFXController.updateCamera(frameSeconds)
		UIController.updateBounces(frameSeconds)
		UIController.setTimeLeft(
			math.clamp(RaceConfig.DURATION_SECONDS - elapsedSeconds, 0, RaceConfig.DURATION_SECONDS)
		)

		-- Dopo il risultato restano la frenata e poi la festa. RIGIOCA intanto si può già premere.
		local stopSeconds = RaceConfig.DURATION_SECONDS + RaceConfig.BRAKE_SECONDS
		if prediction then
			stopSeconds = RaceMath.getStopSeconds(prediction.run)
		end
		local hasStopped = elapsedSeconds >= stopSeconds
		if
			result
			and (hasStopped or not result.rarity)
			and haveOpponentsStopped(elapsedSeconds)
		then
			if not settledSeconds then
				celebrate()
			end
			local seconds = (settledSeconds or 0) + frameSeconds
			settledSeconds = seconds
			if seconds >= AFTER_STOP_SECONDS then
				frameConnection:Disconnect()
			end
		end
	end

	local function findOpponent(userId: number): OpponentCar.Opponent?
		for _, opponent in opponents do
			if opponent.userId == userId then
				return opponent
			end
		end
		return nil
	end

	local function onClickResult(
		userId: number,
		clickNumber: number,
		clickedAt: number,
		rarity: number?,
		isBurned: boolean
	)
		local startGreenAt = greenAt
		if not startGreenAt then
			return
		end
		local elapsedSeconds = workspace:GetServerTimeNow() - startGreenAt
		local opponent = findOpponent(userId)
		if opponent then
			OpponentCar.onClickResult(
				opponent,
				clickNumber,
				clickedAt - startGreenAt,
				rarity,
				isBurned,
				elapsedSeconds
			)
		end
		if not prediction or userId ~= setup.userId then
			return
		end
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

	local function onLuckReveal(userId: number, luckResult: Types.LuckResult)
		local startGreenAt = greenAt
		if not startGreenAt then
			return
		end
		local elapsedSeconds = workspace:GetServerTimeNow() - startGreenAt
		local opponent = findOpponent(userId)
		if opponent then
			OpponentCar.onLuckReveal(opponent, luckResult, elapsedSeconds)
		end
		if not prediction or userId ~= setup.userId then
			return
		end
		RaceMath.advance(prediction.run, elapsedSeconds)
		local shownDistance = RaceMath.getVisualDistance(prediction.run, elapsedSeconds)
		RacePrediction.revealLuck(prediction, luckResult, elapsedSeconds)
		correction += shownDistance - TravelMotion.getDistance(
			prediction.run,
			getOwnTimeline(),
			elapsedSeconds
		)
	end

	-- Se i metri mostrati non sono quelli del server c'è un errore nei calcoli.
	local function checkDistance(raceResult: Types.RacerResult, distance: number)
		if math.abs(distance - raceResult.distance) > 0.01 then
			warn(
				`Corsa {raceId}, {raceResult.userId}: metri diversi, client {distance}, server {raceResult.distance}`
			)
		end
	end

	local function onOpponentLeft(player: Player)
		local opponent = findOpponent(player.UserId)
		-- Chi entra ed esce mentre corre una sua vecchia corsa non cambia la gara.
		if not opponent or opponent.player ~= player then
			return
		end
		table.remove(opponents, table.find(opponents, opponent))
		if winnerCar == opponent.car then
			winnerCar = nil
		end
		if travelOpponent == opponent then
			setTravelOpponent(nil)
		end
		OpponentCar.destroy(opponent)
		UIController.removeOpponent(opponent.userId)
		if not result then
			UIController.showMessage(Texts.formatOpponentLeft(opponent.name))
			hideRarityAt = workspace:GetServerTimeNow() + LEFT_MESSAGE_SECONDS
		end
	end

	local function onRaceResult(results: { Types.RacerResult })
		local ownResult: Types.RacerResult? = nil
		for _, racerResult in results do
			local opponent = findOpponent(racerResult.userId)
			if racerResult.userId == setup.userId then
				ownResult = racerResult
			elseif opponent and not racerResult.hasLeft then
				checkDistance(racerResult, OpponentCar.getFinalDistance(opponent))
			end
			-- Da soli non si vince contro nessuno; chi non è partito non fa festa.
			local isWinner = mode ~= "Solo" and racerResult.place == 1 and not racerResult.isTied
			if isWinner and racerResult.rarity and not racerResult.hasLeft then
				winnerCar = if racerResult.userId == setup.userId
					then car
					else opponent and opponent.car
			end
		end
		if not ownResult then
			return
		end
		local raceResult: Types.RacerResult = ownResult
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
			checkDistance(raceResult, distance)
		end
		if mode == "Solo" then
			UIController.showResult(title, raceResult)
		else
			UIController.showRankedResult(results, raceResult, names, mode)
		end
	end

	UIController.showRace()
	UIController.setRecord(bestDistance)
	UIController.setOpponents(opponentIds)
	SoundController.startEngine(carData)
	InputController.setHandlers(onPressed, onReleased)
	frameConnection = RunService.PreRender:Connect(onFrame)
	leaveConnection = Players.PlayerRemoving:Connect(onOpponentLeft)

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
			leaveConnection:Disconnect()
			SoundController.stopEngine()
			SoundController.setMusicStopped(false)
			ZoneAtmosphere.setLuckSky(nil, 0)
			CosmicTunnel.hide()
			VFXController.reset()
			LuckShow.destroy(luckShow)
			CarRenderer.destroy(car)
			for _, opponent in opponents do
				OpponentCar.destroy(opponent)
			end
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

-- Apre o chiude il pannello della coda.
local function setWaitingMode(mode: Types.RaceMode?)
	waitingMode = mode
	queueUpdateNumber += 1
	UIController.setQueueVisible(mode ~= nil)
	if mode == "Duel" then
		UIController.setQueueText(Texts.QUEUE_SEARCHING)
	elseif mode == "Multiplayer" then
		UIController.setQueueText(Texts.formatWaitingRacers(1, RaceConfig.MULTIPLAYER_MIN_RACERS))
	end
end

-- Quanti aspettano il Multiplayer; startAt c'è solo se il conto alla rovescia è partito.
local function onQueueUpdate(racerCount: number, startAt: number?)
	-- Può arrivare quando si è appena usciti dalla coda.
	if waitingMode ~= "Multiplayer" then
		return
	end
	queueUpdateNumber += 1
	local number = queueUpdateNumber
	if not startAt then
		UIController.setQueueText(
			Texts.formatWaitingRacers(racerCount, RaceConfig.MULTIPLAYER_MIN_RACERS)
		)
		return
	end
	while number == queueUpdateNumber do
		local secondsLeft = math.max(math.ceil(startAt - workspace:GetServerTimeNow()), 0)
		UIController.setQueueText(
			Texts.formatGroupStart(secondsLeft, racerCount, RaceConfig.MULTIPLAYER_MAX_RACERS)
		)
		task.wait(0.1)
	end
end

local function onRaceSetup(raceId: number, setups: { Types.RacerSetup }, mode: Types.RaceMode)
	RaceController.stopRace()
	setWaitingMode(nil)
	lastMode = mode
	for _, setup in setups do
		if setup.userId == Players.LocalPlayer.UserId then
			LobbyController.leave()
			activeRace = createRace(raceId, setup, setups, mode)
			Remotes.RaceReady:FireServer(raceId)
		end
	end
end

local function onRaceStart(raceId: number, greenAt: number)
	if activeRace and activeRace.id == raceId then
		activeRace.onRaceStart(greenAt)
	end
end

local function onClickResult(
	raceId: number,
	userId: number,
	clickNumber: number,
	clickedAt: number,
	rarity: number?,
	isBurned: boolean?
)
	if activeRace and activeRace.id == raceId then
		activeRace.onClickResult(userId, clickNumber, clickedAt, rarity, isBurned == true)
	end
end

local function onLuckReveal(raceId: number, userId: number, luckResult: Types.LuckResult)
	if activeRace and activeRace.id == raceId then
		activeRace.onLuckReveal(userId, luckResult)
	end
end

local function onRaceResult(raceId: number, results: { Types.RacerResult })
	if activeRace and activeRace.id == raceId then
		activeRace.onRaceResult(results)
	end
end

local function requestRace(mode: Types.RaceMode)
	-- Il Solo parte subito, anche per chi era in coda.
	setWaitingMode(if mode == "Solo" then nil else mode)
	Remotes.JoinQueue:FireServer(mode)
end

local function goToLobby()
	RaceController.stopRace()
	MapStreamer.update(0)
	MapStreamer.setRecord(0)
	LobbyController.enter()
end

-- Da fine corsa si va in lobby e si apre subito la scelta degli amici.
local function inviteFromResult()
	goToLobby()
	UIController.openMenu("Friends")
end

-- In Solo si riparte subito; contro altri si aspetta in lobby un nuovo avversario.
local function replay()
	if lastMode ~= "Solo" then
		goToLobby()
	end
	requestRace(lastMode)
end

local function leaveQueue()
	setWaitingMode(nil)
	Remotes.LeaveQueue:FireServer()
end

-- Chi c'è nella gara tra amici aperta; nil quando si chiude. Il server dice anche se siamo dentro e chi
-- ha creato la gara.
local function onPrivateRaceUpdate(
	raceId: number?,
	names: { string },
	isMember: boolean,
	isHost: boolean
)
	privateRaceId = raceId
	if not raceId then
		FriendsController.setRace(nil, false, false)
		return
	end
	FriendsController.setRace(names, isMember, isHost)
end

-- Crea una gara tra amici con questi giocatori e manda l'invito di Roblox a ciascuno. L'amico che non
-- è ancora nel server entra da solo: al suo arrivo prova a entrare nella gara che lo ha invitato.
local function createPrivateRace(players: { Player })
	local userIds: { number } = {}
	for index, player in players do
		userIds[index] = player.UserId
	end
	local raceId = Remotes.CreatePrivateRace:InvokeServer(userIds)
	if not raceId then
		UIController.showLobbyMessage(Texts.PRIVATE_INVALID)
		return
	end
	for _, player in players do
		local ok, problem = pcall(function()
			SocialService:PromptGameInvite(player)
		end)
		if not ok then
			warn(`Invito non mandato a {player.Name}: {problem}`)
		end
	end
end

local function joinPrivateRace()
	Remotes.JoinPrivateRace:InvokeServer(privateRaceId or 0)
end

local function startPrivateRace()
	if privateRaceId then
		local started = Remotes.StartPrivateRace:InvokeServer(privateRaceId)
		if not started then
			UIController.showLobbyMessage(Texts.PRIVATE_NEED_TWO)
		end
	end
end

function RaceController.start()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	-- L'elenco dei giocatori coprirebbe il tempo rimasto.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

	Remotes.QueueUpdate.OnClientEvent:Connect(onQueueUpdate)
	Remotes.RaceSetup.OnClientEvent:Connect(onRaceSetup)
	Remotes.RaceStart.OnClientEvent:Connect(onRaceStart)
	Remotes.ClickResult.OnClientEvent:Connect(onClickResult)
	Remotes.LuckReveal.OnClientEvent:Connect(onLuckReveal)
	Remotes.RaceResult.OnClientEvent:Connect(onRaceResult)
	Remotes.PrivateRaceUpdate.OnClientEvent:Connect(onPrivateRaceUpdate)
	UIController.setReplayHandler(replay)
	UIController.setLeaveQueueHandler(leaveQueue)
	UIController.setLobbyHandler(goToLobby)
	UIController.setInviteHandler(inviteFromResult)
	FriendsController.setHandlers(joinPrivateRace, startPrivateRace, leaveQueue, createPrivateRace)
	LobbyController.setPlayHandler(requestRace)
	goToLobby()
	-- Chi arriva da un invito entra subito nella gara che lo ha invitato, se c'è ancora.
	joinPrivateRace()
end

return RaceController

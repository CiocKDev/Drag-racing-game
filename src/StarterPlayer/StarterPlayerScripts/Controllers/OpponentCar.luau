--!strict
-- L'auto di un avversario nella propria gara: rifà la sua corsa dai click che il server ha accettato.
-- Gli istanti sono in secondi dal verde.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarConfig = require(ReplicatedStorage.Shared.CarConfig)
local CarRenderer = require(script.Parent.CarRenderer)
local LuckMotion = require(ReplicatedStorage.Shared.LuckMotion)
local LuckShow = require(script.Parent.LuckShow)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local RacePrediction = require(ReplicatedStorage.Shared.RacePrediction)
local TravelMotion = require(ReplicatedStorage.Shared.TravelMotion)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeConfig = require(ReplicatedStorage.Shared.UpgradeConfig)

-- I suoi click arrivano in ritardo: in questo tempo l'auto recupera la posizione giusta.
local CORRECTION_SECONDS = 0.25 -- provvisorio

export type Opponent = {
	userId: number,
	-- nil se non è in questo server.
	player: Player?,
	name: string,
	carData: Types.CarData,
	car: Model,
	-- nil finché il server non dice com'è andata la partenza.
	prediction: Types.Prediction?,
	-- Metri a cui l'auto è disegnata, e quanti di questi vanno ancora recuperati.
	visualDistance: number,
	correction: number,
	slowMotion: Types.SlowMotion,
	luckShow: LuckShow.Show,
	-- Marcia di cui si sono già visti gli effetti: se avanza da sola il cambio è automatico.
	shownGear: number,
	-- true se il paracadute si è già aperto.
	hasBraked: boolean,
	-- true se è davanti al giocatore: quando smette di esserlo è un sorpasso.
	isAhead: boolean,
}

local OpponentCar = {}

-- L'auto al via. Va tolta con OpponentCar.destroy.
function OpponentCar.create(setup: Types.RacerSetup): Opponent
	local carData = UpgradeConfig.getUpgradedCar(CarConfig.CARS[setup.carId], setup.upgrades)
	local car = CarRenderer.create(carData, setup.lane, setup.paintId, setup.upgrades)
	local player = Players:GetPlayerByUserId(setup.userId)
	if player then
		CarRenderer.addDriver(car, player)
	else
		CarRenderer.addAbsentDriver(car, setup.userId)
	end
	return {
		userId = setup.userId,
		player = player,
		name = setup.name,
		carData = carData,
		car = car,
		prediction = nil,
		visualDistance = 0,
		correction = 0,
		slowMotion = { anchor = nil, lag = 0 },
		luckShow = LuckShow.create(car, carData, false),
		shownGear = 1,
		hasBraked = false,
		isAhead = false,
	}
end

function OpponentCar.destroy(opponent: Opponent)
	LuckShow.destroy(opponent.luckShow)
	CarRenderer.destroy(opponent.car)
end

function OpponentCar.hasStarted(opponent: Opponent): boolean
	local prediction = opponent.prediction
	return prediction ~= nil and prediction.run.hasStarted
end

local function getDistance(opponent: Opponent, elapsedSeconds: number): number
	local prediction = opponent.prediction
	if not prediction then
		return 0
	end
	RaceMath.advance(prediction.run, elapsedSeconds)
	local timeline = LuckMotion.getTimeline(prediction.run, prediction.luckResult)
	return TravelMotion.getDistance(prediction.run, timeline, elapsedSeconds)
end

-- Il click 0 è la partenza. rarity è nil se l'auto non parte.
function OpponentCar.onClickResult(
	opponent: Opponent,
	clickNumber: number,
	clickSeconds: number,
	rarity: number?,
	isBurned: boolean,
	elapsedSeconds: number
)
	local shownDistance = getDistance(opponent, elapsedSeconds)
	local prediction = opponent.prediction
	if clickNumber == 0 then
		opponent.prediction = RacePrediction.newOpponent(opponent.carData, rarity, isBurned)
		if rarity then
			-- Della partenza arriva l'istante in cui ha iniziato a tenere premuto.
			CarRenderer.playLaunch(opponent.car, RaceMath.getStartQuality(-clickSeconds))
		elseif isBurned then
			CarRenderer.playBurnedStart(opponent.car)
		else
			CarRenderer.stopEngine(opponent.car)
		end
	elseif prediction and rarity then
		RacePrediction.addOpponentClick(
			prediction,
			clickNumber,
			clickSeconds,
			rarity,
			elapsedSeconds
		)
		local run = prediction.run
		opponent.shownGear = run.gear
		CarRenderer.playShift(opponent.car, run.lastShiftQuality, run.lastShiftCloseness)
	end
	opponent.correction += shownDistance - getDistance(opponent, elapsedSeconds)
end

function OpponentCar.onLuckReveal(
	opponent: Opponent,
	luckResult: Types.LuckResult,
	elapsedSeconds: number
)
	local prediction = opponent.prediction
	if not prediction then
		return
	end
	local shownDistance = getDistance(opponent, elapsedSeconds)
	RacePrediction.revealLuck(prediction, luckResult, elapsedSeconds)
	opponent.correction += shownDistance - getDistance(opponent, elapsedSeconds)
end

-- Motore che sale di giri con il semaforo, cambi automatici, scia e paracadute.
local function updateLook(opponent: Opponent, elapsedSeconds: number)
	local prediction = opponent.prediction
	if not prediction then
		-- Quanto stia caricando davvero non si sa: lo dice solo la sua partenza.
		CarRenderer.setEngineLoad(opponent.car, 1 - elapsedSeconds / RaceMath.getLightsAt(0))
		return
	end
	local run = prediction.run
	if not run.hasStarted then
		return
	end
	if run.gear > opponent.shownGear then
		opponent.shownGear = run.gear
		CarRenderer.playShift(opponent.car, run.lastShiftQuality, run.lastShiftCloseness)
	end
	if not opponent.hasBraked and elapsedSeconds >= RaceMath.getParachuteSeconds(run) then
		opponent.hasBraked = true
		CarRenderer.playFinish(opponent.car)
	end
	local boost, luckResult = run.luckBoost, prediction.luckResult
	local isLuckShown = boost ~= nil and elapsedSeconds >= boost.startSeconds
	CarRenderer.setRarity(
		opponent.car,
		if isLuckShown and luckResult then luckResult.rarity else run.rarity
	)
end

-- Gli istanti del suo momento fortuna; nil se non c'è ancora.
function OpponentCar.getLuckTimeline(opponent: Opponent): Types.LuckTimeline?
	local prediction = opponent.prediction
	return if prediction then LuckMotion.getTimeline(prediction.run, prediction.luckResult) else nil
end

-- Va chiamata a ogni fotogramma. elapsedSeconds è nil finché non si sa l'istante del verde; hold è il
-- rallentatore di chi guarda, uguale per tutte le auto: così nessuna sembra sorpassare.
function OpponentCar.update(
	opponent: Opponent,
	elapsedSeconds: number?,
	hold: number,
	frameSeconds: number
)
	if elapsedSeconds then
		opponent.correction *= math.exp(-frameSeconds / CORRECTION_SECONDS)
		local shownDistance, missing = LuckMotion.slowDown(
			opponent.slowMotion,
			getDistance(opponent, elapsedSeconds) + opponent.correction,
			hold
		)
		opponent.visualDistance = shownDistance
		opponent.correction += missing
		updateLook(opponent, elapsedSeconds)
	end
	CarRenderer.update(opponent.car, opponent.visualDistance, frameSeconds)
end

-- Il suo numero e la sua scena. Va chiamata dopo aver spostato la telecamera.
function OpponentCar.updateLuck(opponent: Opponent, elapsedSeconds: number)
	local prediction = opponent.prediction
	LuckShow.update(
		opponent.luckShow,
		OpponentCar.getLuckTimeline(opponent),
		if prediction then prediction.luckResult else nil,
		elapsedSeconds
	)
end

-- true se la corsa e la frenata sono finite.
function OpponentCar.hasStopped(opponent: Opponent, elapsedSeconds: number): boolean
	local prediction = opponent.prediction
	if not prediction or not prediction.run.hasStarted then
		return true
	end
	return elapsedSeconds >= RaceMath.getFinishSeconds(prediction.run) + RaceConfig.BRAKE_SECONDS
end

-- I metri della corsa finita: devono essere quelli del server.
function OpponentCar.getFinalDistance(opponent: Opponent): number
	local prediction = opponent.prediction
	if not prediction then
		return 0
	end
	RaceMath.advance(prediction.run, RaceConfig.DURATION_SECONDS)
	return RaceMath.getVisualDistance(prediction.run, RaceMath.getFinishSeconds(prediction.run))
end

return OpponentCar

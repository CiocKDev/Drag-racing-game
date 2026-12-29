--!strict
-- Una corsa sul client. La propria cambia marcia subito e, quando il server risponde, rifà i conti con
-- la rarità ufficiale; quella di un avversario si ricava dai suoi click già accettati. Rifacendo gli
-- stessi passi si arriva agli stessi metri. Modulo puro.

local RaceMath = require("./RaceMath")
local Types = require("./Types")

local RacePrediction = {}

local function rebuild(prediction: Types.Prediction, elapsedSeconds: number)
	local run = RaceMath.newRun(prediction.run.car, prediction.startResult)
	for _, click in prediction.clicks do
		RaceMath.replayShift(run, click.elapsedSeconds, click.rarity)
	end
	RaceMath.advance(run, elapsedSeconds)
	if prediction.luckResult then
		RaceMath.applyLuck(run, prediction.luckResult)
	end
	prediction.run = run
end

function RacePrediction.new(car: Types.CarData, startResult: Types.StartResult): Types.Prediction
	return {
		startResult = startResult,
		isStartConfirmed = false,
		clicks = {},
		luckResult = nil,
		run = RaceMath.newRun(car, startResult),
	}
end

-- Un click del giocatore. Restituisce il numero da mandare al server, o nil se non conta.
function RacePrediction.click(prediction: Types.Prediction, elapsedSeconds: number): number?
	local run = prediction.run
	RaceMath.advance(run, elapsedSeconds)
	local clickNumber = run.gear
	if not RaceMath.replayShift(run, elapsedSeconds, nil) then
		return nil
	end
	table.insert(prediction.clicks, {
		number = clickNumber,
		elapsedSeconds = elapsedSeconds,
		rarity = nil,
	})
	return clickNumber
end

-- Risposta del server sulla partenza: rarity è nil se per il server l'auto non parte.
function RacePrediction.confirmStart(
	prediction: Types.Prediction,
	rarity: number?,
	elapsedSeconds: number
)
	if prediction.isStartConfirmed then
		return
	end
	prediction.isStartConfirmed = true
	if rarity then
		prediction.startResult = { rarity = rarity, hasStarted = true, isBurned = false }
	elseif prediction.startResult.hasStarted then
		prediction.startResult = RaceMath.getMissedStart()
	end
	rebuild(prediction, elapsedSeconds)
end

-- Risposta del server su un cambio: rarity è nil se il click è stato rifiutato.
function RacePrediction.confirmClick(
	prediction: Types.Prediction,
	clickNumber: number,
	rarity: number?,
	elapsedSeconds: number
)
	for index, click in prediction.clicks do
		if click.number == clickNumber and not click.rarity then
			if rarity then
				click.rarity = rarity
			else
				table.remove(prediction.clicks, index)
			end
			rebuild(prediction, elapsedSeconds)
			return
		end
	end
end

-- La corsa di un avversario, con la partenza già decisa dal server.
function RacePrediction.newOpponent(
	car: Types.CarData,
	rarity: number?,
	isBurned: boolean
): Types.Prediction
	local startResult = RaceMath.getMissedStart()
	if rarity then
		startResult = { rarity = rarity, hasStarted = true, isBurned = false }
	elseif isBurned then
		startResult.isBurned = true
	end
	local prediction = RacePrediction.new(car, startResult)
	prediction.isStartConfirmed = true
	return prediction
end

-- Un cambio di un avversario, fatto a clickSeconds dal verde. Arriva in ritardo: si rifanno i conti.
function RacePrediction.addOpponentClick(
	prediction: Types.Prediction,
	clickNumber: number,
	clickSeconds: number,
	rarity: number,
	elapsedSeconds: number
)
	table.insert(prediction.clicks, {
		number = clickNumber,
		elapsedSeconds = clickSeconds,
		rarity = rarity,
	})
	rebuild(prediction, elapsedSeconds)
end

-- Il momento fortuna rivelato dal server.
function RacePrediction.revealLuck(
	prediction: Types.Prediction,
	luckResult: Types.LuckResult,
	elapsedSeconds: number
)
	prediction.luckResult = luckResult
	rebuild(prediction, elapsedSeconds)
end

-- true se la rarità attuale è quella ufficiale, cioè il server ha risposto a tutto.
function RacePrediction.isConfirmed(prediction: Types.Prediction): boolean
	for _, click in prediction.clicks do
		if not click.rarity then
			return false
		end
	end
	return prediction.isStartConfirmed
end

return RacePrediction

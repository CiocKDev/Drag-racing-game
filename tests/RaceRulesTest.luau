-- Controlla ciò che il server accetta e che client e server arrivino allo stesso risultato.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RacePrediction = require("../src/ReplicatedStorage/Shared/RacePrediction")
local RaceRules = require("../src/ReplicatedStorage/Shared/RaceRules")

local car = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
-- Un orario realistico: con numeri così grandi si vedono anche gli errori di arrotondamento.
local GREEN_AT = 1798412345.678
local PRESSED_AT = GREEN_AT - RaceConfig.IDEAL_HOLD_SECONDS
local FIRST_IDEAL = car.gearSeconds[1] - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
local NAN = 0 / 0

local function newStartedRacer()
	local racer = RaceRules.newRacer(car, GREEN_AT)
	assert(RaceRules.submitStart(racer, PRESSED_AT, nil, GREEN_AT + 0.05, 0.5))
	return racer
end

local function getShiftedAt(racer): number
	return GREEN_AT + racer.run.gearStartSeconds + FIRST_IDEAL
end

-- Gioca una corsa con client e server separati dalla rete. getDelay dà il ritardo di ogni messaggio;
-- i messaggi arrivano sempre in ordine, come nei RemoteEvent.
local function playWithNetwork(random, getDelay: () -> number, fps: number, errorSeconds: number)
	local racer = RaceRules.newRacer(car, GREEN_AT)
	local prediction = nil
	local toServer, toClient = {}, {}
	local rejectedCount = 0

	local function send(queue, now: number, message)
		local previous = queue[#queue]
		message.arrivesAt = math.max(now + getDelay(), if previous then previous.arrivesAt else 0)
		table.insert(queue, message)
	end

	local clickAt = nil
	for frame = 0, math.ceil((RaceConfig.DURATION_SECONDS + 5) * fps) do
		local now = GREEN_AT + frame / fps
		if not prediction then
			local startResult = RaceRules.judgeHold(GREEN_AT, PRESSED_AT, nil, 0)
			prediction = RacePrediction.new(car, startResult)
			send(toServer, now, { number = 0, at = PRESSED_AT })
		end
		while toServer[1] and toServer[1].arrivesAt <= now do
			local message = table.remove(toServer, 1)
			local isValid
			if message.number == 0 then
				isValid = RaceRules.submitStart(racer, message.at, nil, now, random:NextNumber())
			else
				isValid = RaceRules.submitShift(
					racer,
					message.number,
					message.at,
					now,
					random:NextNumber()
				)
			end
			rejectedCount += if isValid then 0 else 1
			send(toClient, now, {
				number = message.number,
				rarity = if isValid then racer.run.rarity else nil,
			})
		end
		while toClient[1] and toClient[1].arrivesAt <= now do
			local message = table.remove(toClient, 1)
			if message.number == 0 then
				RacePrediction.confirmStart(prediction, message.rarity, now - GREEN_AT)
			else
				RacePrediction.confirmClick(
					prediction,
					message.number,
					message.rarity,
					now - GREEN_AT
				)
			end
		end
		local run = prediction.run
		RaceMath.advance(run, now - GREEN_AT)
		if RaceMath.canShift(run) then
			clickAt = GREEN_AT
				+ run.gearStartSeconds
				+ RaceMath.getGearSeconds(run)
				- RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
				+ errorSeconds
			if now >= clickAt then
				local number = RacePrediction.click(prediction, now - GREEN_AT)
				if number then
					send(toServer, now, { number = number, at = now })
				end
			end
		end
	end
	if not racer.run then
		RaceRules.missStart(racer)
	end
	RaceMath.advance(racer.run, RaceConfig.DURATION_SECONDS)
	return racer.run, prediction, rejectedCount
end

local function createRandom(seed: number)
	local state = seed
	return {
		NextNumber = function()
			state = (state * 48271) % 2147483647
			return state / 2147483647
		end,
	}
end

return {
	["client e server hanno stessa rarità e stessi metri con qualsiasi ritardo"] = function()
		local random = createRandom(5)
		for _, maxDelay in { 0, 0.05, 0.3, 0.9 } do
			for _, fps in { 24, 60, 144 } do
				for index = 1, 15 do
					local run, prediction, rejectedCount = playWithNetwork(random, function()
						return maxDelay * (0.5 + random:NextNumber() / 2)
					end, fps, (index % 5) * 0.07)
					assert(rejectedCount == 0, `ritardo {maxDelay}: click buoni rifiutati`)
					assert(RacePrediction.isConfirmed(prediction))
					assert(run.rarity == prediction.run.rarity, "rarità diverse")
					assert(run.distance == prediction.run.distance, "metri diversi")
					assert(run.hasStarted and run.distance > 0)
				end
			end
		end
	end,

	["anche se alcuni click arrivano troppo tardi il risultato è lo stesso"] = function()
		local random = createRandom(9)
		local totalRejected = 0
		for _ = 1, 60 do
			local run, prediction, rejectedCount = playWithNetwork(random, function()
				return if random:NextNumber() < 0.25 then 1.3 else 0.1
			end, 60, 0.05)
			totalRejected += rejectedCount
			assert(run.rarity == prediction.run.rarity, "rarità diverse")
			assert(run.distance == prediction.run.distance, "metri diversi")
		end
		assert(totalRejected > 0, "il test non prova nessun rifiuto")
	end,

	["un click nel futuro o troppo vecchio è rifiutato"] = function()
		local racer = newStartedRacer()
		local clickedAt = getShiftedAt(racer)
		assert(not RaceRules.submitShift(racer, 1, clickedAt, clickedAt - 0.5, 0.5))
		local tooLate = clickedAt + RaceConfig.MAX_CLICK_DELAY_SECONDS + 0.01
		assert(not RaceRules.submitShift(racer, 1, clickedAt, tooLate, 0.5))
		assert(racer.run.gear == 1)
		assert(RaceRules.submitShift(racer, 1, clickedAt, clickedAt + 0.1, 0.5))
	end,

	["un click doppio, fuori ordine o prima del blocco è rifiutato"] = function()
		local racer = newStartedRacer()
		local firstAt = getShiftedAt(racer)
		assert(not RaceRules.submitShift(racer, 2, firstAt, firstAt, 0.5), "salta una marcia")
		assert(RaceRules.submitShift(racer, 1, firstAt, firstAt, 0.5))
		local rarity = racer.run.rarity
		assert(not RaceRules.submitShift(racer, 1, firstAt, firstAt, 0.99), "doppio")
		assert(not RaceRules.submitShift(racer, 1, firstAt + 0.5, firstAt + 0.5, 0.99))
		assert(not RaceRules.submitShift(racer, 2, firstAt - 0.5, firstAt, 0.99), "nel passato")
		assert(not RaceRules.submitShift(racer, 2, firstAt + 0.05, firstAt + 0.05, 0.99))
		assert(racer.run.gear == 2 and racer.run.rarity == rarity)
	end,

	["valori sbagliati non valgono e non rompono nulla"] = function()
		local bad: { any } = { NAN, math.huge, -math.huge, "1", true, {}, -5, 1.5 }
		local racer = newStartedRacer()
		local clickedAt = getShiftedAt(racer)
		for _, value in bad do
			assert(not RaceRules.submitShift(racer, value, clickedAt, clickedAt, 0.5))
			assert(not RaceRules.submitShift(racer, 1, value, clickedAt, 0.5))
			local fresh = RaceRules.newRacer(car, GREEN_AT)
			assert(not RaceRules.submitStart(fresh, value, nil, GREEN_AT, 0.5))
			assert(not RaceRules.submitStart(fresh, PRESSED_AT, value, GREEN_AT, 0.5))
			assert(fresh.run == nil)
		end
		assert(not RaceRules.submitShift(racer, nil, nil, clickedAt, 0.5))
		assert(RaceRules.submitShift(racer, 1, clickedAt, clickedAt, 0.5), "la corsa si è rotta")
	end,

	["la partenza vale una volta sola, in tempo e dentro il semaforo"] = function()
		local function submit(pressedAt: number, releasedAt: number?, now: number): boolean
			return RaceRules.submitStart(
				RaceRules.newRacer(car, GREEN_AT),
				pressedAt,
				releasedAt,
				now,
				0.5
			)
		end
		local lightsAt = RaceMath.getLightsAt(GREEN_AT)
		assert(not submit(lightsAt - 0.01, nil, GREEN_AT), "prima delle luci")
		assert(not submit(GREEN_AT, nil, GREEN_AT), "dopo il verde")
		assert(not submit(PRESSED_AT, nil, GREEN_AT - 0.5), "prima del tempo")
		assert(not submit(PRESSED_AT, nil, GREEN_AT + 1.1), "troppo tardi")
		assert(not submit(PRESSED_AT, PRESSED_AT - 0.1, GREEN_AT), "rilascio prima")
		local racer = newStartedRacer()
		local run = racer.run
		assert(not RaceRules.submitStart(racer, PRESSED_AT, nil, GREEN_AT, 0.99))
		assert(racer.run == run)
	end,

	["chi brucia, lascia prima o non preme non parte e finisce subito"] = function()
		local burnedAt = RaceMath.getLightsAt(GREEN_AT)
		local decidedAt = burnedAt + RaceConfig.BURN_HOLD_SECONDS
		local burned = RaceRules.newRacer(car, GREEN_AT)
		assert(RaceRules.submitStart(burned, burnedAt, nil, decidedAt, 0.99))
		local released = RaceRules.newRacer(car, GREEN_AT)
		local releasedAt = GREEN_AT - 0.1
		assert(RaceRules.submitStart(released, PRESSED_AT, releasedAt, releasedAt, 0.99))
		local missing = RaceRules.newRacer(car, GREEN_AT)
		RaceRules.missStart(missing)
		for _, racer in { burned, released, missing } do
			assert(not racer.run.hasStarted)
			assert(racer.finishAt < GREEN_AT + RaceConfig.DURATION_SECONDS)
			assert(not RaceRules.submitShift(racer, 1, GREEN_AT + 1.5, GREEN_AT + 1.5, 0.99))
			RaceMath.advance(racer.run, RaceConfig.DURATION_SECONDS)
			assert(racer.run.distance == 0)
		end
	end,

	["un click valido arriva sempre prima della fine"] = function()
		for id, data in CarConfig.CARS do
			local startResult = { rarity = 500, hasStarted = true, isBurned = false }
			local lastShift = RaceMath.getLastAutoShiftSeconds(RaceMath.newRun(data, startResult))
			local lastArrival = lastShift + RaceConfig.MAX_CLICK_DELAY_SECONDS
			assert(lastArrival < RaceConfig.DURATION_SECONDS, id)
		end
		-- La partenza mancata per silenzio si scopre prima che la corsa debba chiudersi.
		assert(RaceConfig.MAX_CLICK_DELAY_SECONDS < RaceConfig.FAILED_START_SECONDS)
	end,

	["la classifica conta i metri interi, e chi è uscito sta dietro a chi non è partito"] = function()
		local results = {
			{ distance = 0, hasLeft = false },
			{ distance = 500.4, hasLeft = false },
			{ distance = 0, hasLeft = true },
			{ distance = 499.6, hasLeft = false },
		}
		local expected = { { 3, false }, { 1, true }, { 4, false }, { 1, true } }
		for index, values in expected do
			local place, isTied = RaceRules.getPlace(results, index)
			assert(place == values[1] and isTied == values[2], `{index}: {place}`)
		end
	end,
}

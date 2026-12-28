-- Controlla il momento fortuna: soglie, frequenza degli eventi, scintilla e punto di arrivo.
-- Stampa anche la tabella con la frequenza vera di ogni evento.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RacePrediction = require("../src/ReplicatedStorage/Shared/RacePrediction")
local RaceRules = require("../src/ReplicatedStorage/Shared/RaceRules")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local GREEN_AT = 1798412345.678
local RACES_PER_SKILL = 20000
local SPARK_RACES = 1000000
local DURATION = RaceConfig.DURATION_SECONDS
local WORLD_END = LuckConfig.WORLD_END
local ROAD_LENGTH = ZoneConfig.ROAD_LENGTH

local firstCar = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
local strongCar = {
	id = "Strong",
	potential = firstCar.potential * 3,
	gearSeconds = firstCar.gearSeconds,
	colorHex = "",
}

-- Errore tipico, in secondi, a ogni comando.
local SKILLS = {
	{ name = "scarso", errorSeconds = 0.16 },
	{ name = "medio", errorSeconds = 0.08 },
	{ name = "bravo", errorSeconds = 0.04 },
}

-- Errore casuale a campana: quasi sempre vicino a quello tipico, a volte molto più grande.
local function getError(errorSeconds: number): number
	local radius = math.sqrt(-2 * math.log(1 - math.random()))
	return errorSeconds * radius * math.cos(2 * math.pi * math.random())
end

-- Una corsa come la vede il server, fino all'ultimo cambio. Un click fuori dal possibile si perde.
local function playRace(car, errorSeconds: number)
	local racer = RaceRules.newRacer(car, GREEN_AT)
	local pressedAt = GREEN_AT - RaceConfig.IDEAL_HOLD_SECONDS + getError(errorSeconds)
	local decidedAt = math.min(pressedAt + RaceConfig.BURN_HOLD_SECONDS, GREEN_AT)
	if not RaceRules.submitStart(racer, pressedAt, nil, decidedAt, math.random()) then
		RaceRules.missStart(racer)
	end
	local run = racer.run
	while RaceMath.canShift(run) do
		local gear = run.gear
		local idealSeconds = car.gearSeconds[gear] - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
		local clickedAt = GREEN_AT + run.gearStartSeconds + idealSeconds + getError(errorSeconds)
		if not RaceRules.submitShift(racer, gear, clickedAt, clickedAt, math.random()) then
			RaceMath.advance(run, run.gearStartSeconds + car.gearSeconds[gear] + 1)
		end
	end
	return racer
end

local function startRacer(car, rarity: number)
	local racer = RaceRules.newRacer(car, GREEN_AT)
	racer.run = RaceMath.newRun(car, { rarity = rarity, hasStarted = true, isBurned = false })
	return racer
end

-- Una corsa che finisce i cambi con questa rarità: i primi si fanno subito o si lasciano al motore,
-- l'ultimo porta tutta la rarità. Così si provano i momenti fortuna più precoci e più tardivi.
local function finishShifts(car, rarity: number, isEarly: boolean)
	local racer = startRacer(car, 2)
	local run = racer.run
	for gear = 1, #car.gearSeconds do
		local limitSeconds = car.gearSeconds[gear] + RaceConfig.LIMITER_SECONDS
		local clickSeconds = run.gearStartSeconds
			+ (if isEarly then RaceConfig.CLICK_LOCKOUT_SECONDS + 0.001 else limitSeconds - 0.001)
		local newRarity = if gear == #car.gearSeconds then rarity else 2
		assert(RaceMath.replayShift(run, clickSeconds, newRarity))
	end
	return racer
end

local function getNormalDistance(racer): number
	local run = table.clone(racer.run)
	RaceMath.advance(run, DURATION)
	return run.distance
end

local function getAllEvents()
	local events = table.clone(LuckConfig.EVENTS)
	table.insert(events, WORLD_END)
	return events
end

return {
	["gli eventi sono in ordine, con un nome e tempi giusti"] = function()
		local previous = nil
		for _, event in getAllEvents() do
			assert(LuckConfig.getEvent(event.id) == event)
			assert(event.suspenseSeconds > RaceConfig.MAX_CLICK_DELAY_SECONDS, event.id)
			if previous then
				assert(event.minRarity > previous.minRarity, `{event.id}: soglia troppo bassa`)
				assert(event.suspenseSeconds >= previous.suspenseSeconds, event.id)
				assert(event.sceneSeconds > 0, event.id)
				assert(Texts.EVENT_NAMES[event.id], `manca il nome di {event.id}`)
			end
			previous = event
		end
		assert(LuckConfig.EVENTS[1].minRarity == RaceConfig.MIN_RARITY)
		assert(LuckConfig.EVENTS[1].distanceFactor == 1)
		assert(RaceConfig.MAX_CLICK_RARITY < WORLD_END.minRarity)
		assert(LuckConfig.getEvent("Boh") == nil)
	end,

	["l'evento scatta esattamente alla soglia"] = function()
		for index, event in LuckConfig.EVENTS do
			assert(LuckConfig.getEventForRarity(event.minRarity) == event)
			if index > 1 then
				local before = LuckConfig.getEventForRarity(event.minRarity - 0.01)
				assert(before == LuckConfig.EVENTS[index - 1])
			end
		end
		local best = LuckConfig.getEventForRarity(RaceConfig.MAX_CLICK_RARITY)
		assert(best == LuckConfig.EVENTS[#LuckConfig.EVENTS])
	end,

	["gli eventi fino al secondo livello non allungano la corsa"] = function()
		for _, car in CarConfig.CARS do
			for level = 0, 2 do
				local event = LuckConfig.EVENTS[level + 1]
				for _, isEarly in { true, false } do
					local racer = finishShifts(car, event.minRarity, isEarly)
					RaceRules.decideLuck(racer, 0.5, 0.5)
					assert(racer.finishAt == GREEN_AT + DURATION, event.id)
				end
			end
		end
	end,

	["tabella: chi è più bravo ha più eventi, e quelli rari restano rari"] = function()
		math.randomseed(1)
		print("Frequenza degli eventi, su " .. RACES_PER_SKILL .. " corse per giocatore")
		local previousShare = 0
		for _, skill in SKILLS do
			local counts = {}
			local startedCount = 0
			for _ = 1, RACES_PER_SKILL do
				local racer = playRace(firstCar, skill.errorSeconds)
				local luckResult = RaceRules.decideLuck(racer, math.random(), math.random())
				local id = if luckResult then luckResult.eventId else "NonPartito"
				counts[id] = (counts[id] or 0) + 1
				startedCount += if luckResult then 1 else 0
			end
			local row = {}
			for _, event in getAllEvents() do
				local percent = (counts[event.id] or 0) / startedCount * 100
				table.insert(row, string.format("%s %.2f%%", event.id, percent))
			end
			print(
				`  {skill.name} ({skill.errorSeconds} s), partenze riuscite {startedCount}: {table.concat(
					row,
					", "
				)}`
			)
			local eventShare = 1 - counts.NoEvent / startedCount
			assert(
				eventShare > previousShare,
				`{skill.name}: non ha più eventi di chi è peggiore`
			)
			previousShare = eventShare
			for level = 2, 5 do
				local rarer = counts[LuckConfig.EVENTS[level + 1].id] or 0
				local common = counts[LuckConfig.EVENTS[level].id] or 0
				assert(rarer <= common, `{skill.name}: il livello {level} è troppo comune`)
			end
		end
	end,

	["FINE DEL MONDO esce circa 1 volta su 1000 con click ottimi o pessimi"] = function()
		math.randomseed(2)
		for _, rarity in { RaceConfig.MIN_RARITY, RaceConfig.MAX_CLICK_RARITY } do
			-- La corsa è già finita: ogni prova rifà solo l'estrazione, quella vera del server.
			local racer = finishShifts(firstCar, rarity, false)
			RaceMath.advance(racer.run, DURATION)
			local count = 0
			for _ = 1, SPARK_RACES do
				racer.luckResult = nil
				local luckResult = RaceRules.decideLuck(racer, math.random(), math.random())
				if luckResult.eventId == WORLD_END.id then
					count += 1
					assert(luckResult.rarity == 1000000000000)
				end
			end
			-- Lo scarto normale è circa 32 su 1000.
			assert(math.abs(count - 1000) < 130, `rarità {rarity}: {count} volte`)
		end
	end,

	["ogni evento porta almeno alla distanza normale e più è raro più va lontano"] = function()
		for _, car in { firstCar, strongCar } do
			for _, isEarly in { true, false } do
				local previousDistance = 0
				for exponent = 1, 48 do
					local rarity = math.min(10 ^ (exponent / 4), RaceConfig.MAX_CLICK_RARITY)
					local racer = finishShifts(car, math.max(rarity, 2), isEarly)
					local normalDistance = getNormalDistance(racer)
					local distance = RaceRules.decideLuck(racer, 0.5, 0.5).distance
					assert(distance >= normalDistance, `rarità {rarity}: perde metri`)
					assert(distance >= previousDistance, `rarità {rarity}: va meno lontano`)
					previousDistance = distance
				end
			end
		end
	end,

	["gli eventi rari vanno più lontano con auto migliori"] = function()
		for level = 1, 5 do
			local event = LuckConfig.EVENTS[level + 1]
			local function getDistance(car): number
				local racer = finishShifts(car, event.minRarity, false)
				return RaceRules.decideLuck(racer, 0.5, 0.5).distance
			end
			assert(getDistance(strongCar) > getDistance(firstCar) * 1.5, event.id)
		end
	end,

	["solo FINE DEL MONDO porta la prima auto in fondo, anche con click pessimi"] = function()
		local lastZone = ZoneConfig.ZONES[#ZoneConfig.ZONES]
		local worst = finishShifts(firstCar, RaceConfig.MIN_RARITY, false)
		local worldEnd = RaceRules.decideLuck(worst, 0, 0)
		assert(worldEnd.eventId == WORLD_END.id and worldEnd.distance >= ROAD_LENGTH * 0.95)
		local best = finishShifts(firstCar, RaceConfig.MAX_CLICK_RARITY, false)
		local distance = RaceRules.decideLuck(best, LuckConfig.WORLD_END_CHANCE, 0.99).distance
		assert(ZoneConfig.getZoneAt(distance) ~= lastZone, `arriva a {distance}`)
	end,

	["l'arrivo di FINE DEL MONDO cambia ogni volta ma non con l'auto"] = function()
		local function getDistance(car, arrivalValue: number): number
			return RaceRules.decideLuck(finishShifts(car, 50, false), 0, arrivalValue).distance
		end
		assert(getDistance(firstCar, 0.2) < getDistance(firstCar, 0.8))
		assert(getDistance(firstCar, 0.5) == getDistance(strongCar, 0.5))
	end,

	["l'accelerazione è fluida, non torna indietro e finisce ai metri esatti"] = function()
		for _, car in { firstCar, strongCar } do
			for _, event in getAllEvents() do
				for _, isEarly in { true, false } do
					local racer =
						finishShifts(car, math.min(event.minRarity, 999999999999), isEarly)
					local luckResult = RaceRules.decideLuck(racer, 0.5, 0.999, event.id)
					local finishSeconds = racer.finishAt - GREEN_AT
					local run = table.clone(racer.run)
					local label = `{car.id}, {event.id}, presto {isEarly}`

					local stopSeconds = finishSeconds + RaceConfig.BRAKE_SECONDS
					-- Si riparte dal verde con gli stessi cambi, come fa il client.
					local replay = finishShifts(car, run.rarity, isEarly).run
					RaceMath.applyLuck(replay, luckResult)
					local previousDistance =
						RaceMath.getVisualDistance(replay, replay.stepCount / 60)
					local previousSpeed = nil
					for frame = replay.stepCount + 1, math.ceil(stopSeconds * 60) do
						RaceMath.advance(replay, frame / 60)
						local distance = RaceMath.getVisualDistance(replay, frame / 60)
						local speed = (distance - previousDistance) * 60
						assert(speed >= -1e-3, `{label}: torna indietro`)
						if frame / 60 < finishSeconds then
							local revs = RaceMath.getRevs(replay, frame / 60)
							assert(revs < 1, `{label}: motore sul limitatore`)
						end
						if previousSpeed then
							-- Uno strappo sarebbe un salto di velocità in un solo fotogramma.
							local limit = 40 + luckResult.distance / 50
							assert(math.abs(speed - previousSpeed) < limit, `{label}: strappo`)
						end
						previousDistance, previousSpeed = distance, speed
					end
					assert(previousDistance < ROAD_LENGTH, `{label}: esce dalla strada`)
					local official = RaceMath.getVisualDistance(run, RaceMath.getFinishSeconds(run))
					assert(math.abs(official - luckResult.distance) < 1e-6, label)
				end
			end
		end
	end,

	["il client arriva agli stessi metri, anche se la risposta è in ritardo"] = function()
		math.randomseed(3)
		for _, event in getAllEvents() do
			for _, delaySeconds in { 0, 0.3, 2 } do
				local startResult = { rarity = 500, hasStarted = true, isBurned = false }
				local prediction = RacePrediction.new(firstCar, startResult)
				RacePrediction.confirmStart(prediction, 500, 0)
				local racer = startRacer(firstCar, 500)
				for gear = 1, #firstCar.gearSeconds do
					local clickSeconds = racer.run.gearStartSeconds
						+ firstCar.gearSeconds[gear]
						- 0.4
					local clickedAt = GREEN_AT + clickSeconds
					assert(RacePrediction.click(prediction, clickSeconds) == gear)
					assert(RaceRules.submitShift(racer, gear, clickedAt, clickedAt, math.random()))
					RacePrediction.confirmClick(prediction, gear, racer.run.rarity, clickSeconds)
				end
				local luckSeconds = racer.run.gearStartSeconds
				local luckResult = RaceRules.decideLuck(racer, 0.5, 0.5, event.id)
				RacePrediction.revealLuck(prediction, luckResult, luckSeconds + delaySeconds)
				local finishSeconds = RaceMath.getFinishSeconds(prediction.run)
				assert(math.abs(finishSeconds - RaceMath.getFinishSeconds(racer.run)) < 1e-5)
				RaceMath.advance(prediction.run, finishSeconds)
				local distance = RaceMath.getVisualDistance(prediction.run, finishSeconds)
				assert(math.abs(distance - luckResult.distance) < 1e-6, event.id)
			end
		end
	end,

	["la fortuna si decide una volta sola, a cambi finiti"] = function()
		local racer = startRacer(firstCar, 500)
		local lastShiftSeconds = 0
		for _, gearSeconds in firstCar.gearSeconds do
			lastShiftSeconds += gearSeconds + RaceConfig.LIMITER_SECONDS
		end
		local dueAt = RaceRules.getLuckDueAt(racer)
		local expected = GREEN_AT + lastShiftSeconds + RaceConfig.MAX_CLICK_DELAY_SECONDS
		assert(math.abs(dueAt - expected) < 1e-5)
		local clicked = finishShifts(firstCar, 500, true)
		assert(RaceRules.getLuckDueAt(clicked) == GREEN_AT + clicked.run.gearStartSeconds)

		assert(RaceRules.decideLuck(racer, 0.5, 0.5))
		assert(RaceRules.decideLuck(racer, 0, 0.5) == nil, "deciso due volte")
		assert(math.abs(racer.run.gearStartSeconds - lastShiftSeconds) < 1e-9)
		local gear = #firstCar.gearSeconds
		assert(not RaceRules.submitShift(racer, gear, dueAt - 1.5, dueAt, 0.99))
	end,

	["chi non parte non riceve eventi"] = function()
		local racer = RaceRules.newRacer(firstCar, GREEN_AT)
		assert(RaceRules.decideLuck(racer, 0, 0) == nil)
		RaceRules.missStart(racer)
		assert(RaceRules.decideLuck(racer, 0, 0, WORLD_END.id) == nil)
		assert(racer.luckResult == nil and RaceRules.getLuckDueAt(racer) == math.huge)
	end,
}

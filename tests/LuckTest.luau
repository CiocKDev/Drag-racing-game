-- Controlla il momento fortuna: soglie, frequenza degli eventi, scintilla e punto di arrivo.
-- Stampa anche la tabella con la frequenza vera di ogni evento.

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")
local RacePrediction = require("../src/ReplicatedStorage/Shared/RacePrediction")
local RaceRules = require("../src/ReplicatedStorage/Shared/RaceRules")
local Texts = require("../src/ReplicatedStorage/Shared/Texts")
local UpgradeConfig = require("../src/ReplicatedStorage/Shared/UpgradeConfig")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local GREEN_AT = 1798412345.678
local RACES_PER_SKILL = 20000
local SPARK_RACES = 1000000
local DURATION = RaceConfig.DURATION_SECONDS
local WORLD_END = LuckConfig.WORLD_END
local ROAD_LENGTH = ZoneConfig.ROAD_LENGTH

local firstCar = CarConfig.CARS[CarConfig.DEFAULT_CAR_ID]
-- La più forte: è l'unica fascia con tutti gli eventi.
local bestCar = CarConfig.CAR_LIST[#CarConfig.CAR_LIST]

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
		local lengthSeconds = RaceMath.getGearSeconds(run)
		local idealSeconds = lengthSeconds - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
		local clickedAt = GREEN_AT + run.gearStartSeconds + idealSeconds + getError(errorSeconds)
		if not RaceRules.submitShift(racer, gear, clickedAt, clickedAt, math.random()) then
			RaceMath.advance(run, run.gearStartSeconds + lengthSeconds + 1)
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
-- hitCount è quanti cambi contano come azzeccati: tutti, se non è indicato.
local function finishShifts(car, rarity: number, isEarly: boolean, hitCount: number?)
	local racer = startRacer(car, 2)
	local run = racer.run
	for gear = 1, #car.gearSeconds do
		local limitSeconds = RaceMath.getGearSeconds(run) + RaceConfig.LIMITER_SECONDS
		local clickSeconds = run.gearStartSeconds
			+ (if isEarly then RaceConfig.CLICK_LOCKOUT_SECONDS + 0.001 else limitSeconds - 0.001)
		local newRarity = if gear == #car.gearSeconds then rarity else 2
		run.hitCount = hitCount or #car.gearSeconds
		assert(RaceMath.replayShift(run, clickSeconds, newRarity))
	end
	return racer
end

local function getNormalDistance(racer): number
	local run = table.clone(racer.run)
	RaceMath.advance(run, DURATION)
	return run.distance
end

-- Tutti gli eventi possibili con un'auto, in ordine.
local function getAllEvents(car)
	local events = table.clone(LuckConfig.getEvents(car))
	table.insert(events, WORLD_END)
	return events
end

return {
	["gli eventi sono in ordine, con un nome e tempi giusti"] = function()
		local previous = nil
		for _, event in getAllEvents(bestCar) do
			assert(LuckConfig.getEvent(event.id) == event)
			assert(event.suspenseSeconds > RaceConfig.MAX_CLICK_DELAY_SECONDS, event.id)
			if previous then
				assert(event.minRarity > previous.minRarity, `{event.id}: soglia troppo bassa`)
				assert(event.suspenseSeconds >= previous.suspenseSeconds, event.id)
				assert(event.sceneSeconds > 0, event.id)
				assert(event.minHitShare >= previous.minHitShare, event.id)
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
		for _, car in { firstCar, bestCar } do
			local events = LuckConfig.getEvents(car)
			for index, event in events do
				assert(LuckConfig.getEventForRarity(event.minRarity, car) == event)
				if index > 1 then
					local before = LuckConfig.getEventForRarity(event.minRarity - 0.01, car)
					assert(before == events[index - 1])
				end
			end
		end
		local best = LuckConfig.getEventForRarity(RaceConfig.MAX_CLICK_RARITY, bestCar)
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

	["tabella: eventi più rari se più potenti, e solo con abbastanza cambi azzeccati"] = function()
		math.randomseed(1)
		local events = getAllEvents(bestCar)
		local shiftCount = #firstCar.gearSeconds
		-- Corse e punteggi divisi per cambi azzeccati, sommando tutti i giocatori.
		local byHits = {}
		for hits = 0, shiftCount do
			byHits[hits] = { total = 0 }
		end
		local function printRow(label: string, counts)
			local row = {}
			for _, event in events do
				local percent = (counts[event.id] or 0) / counts.total * 100
				table.insert(row, string.format("%s %.2f%%", event.id, percent))
			end
			print(`  {label}: {table.concat(row, ", ")} ({counts.total} corse)`)
		end
		print(`Frequenza degli eventi per giocatore, con {bestCar.id}`)
		local previousShare = 0
		for _, skill in SKILLS do
			local counts = { total = 0 }
			for _ = 1, RACES_PER_SKILL do
				local racer = playRace(bestCar, skill.errorSeconds)
				local luckResult = RaceRules.decideLuck(racer, math.random(), math.random())
				if luckResult then
					local hits = racer.run.hitCount
					for _, group in { counts, byHits[hits] } do
						group.total += 1
						group[luckResult.eventId] = (group[luckResult.eventId] or 0) + 1
					end
				end
			end
			printRow(`{skill.name} ({skill.errorSeconds} s)`, counts)
			local eventShare = 1 - counts.NoEvent / counts.total
			assert(
				eventShare > previousShare,
				`{skill.name}: non ha più eventi di chi è peggiore`
			)
			previousShare = eventShare
		end
		print("Frequenza degli eventi per cambi azzeccati")
		for hits = 0, shiftCount do
			local counts = byHits[hits]
			printRow(`{hits} su {shiftCount}`, counts)
			for index = 2, #events do
				local event = events[index]
				local count = counts[event.id] or 0
				if event.minHitShare > hits / shiftCount then
					assert(count == 0, `{event.id} con {hits} cambi azzeccati`)
				elseif index > 2 then
					local easier = counts[events[index - 1].id] or 0
					assert(count <= easier, `{hits} azzeccati: {event.id} è troppo comune`)
				end
			end
		end
	end,

	["FINE DEL MONDO esce circa 1 volta su 1000 solo con tutti i cambi azzeccati"] = function()
		math.randomseed(2)
		local shiftCount = #firstCar.gearSeconds
		for hits = 0, shiftCount do
			-- La corsa è già finita: ogni prova rifà solo l'estrazione, quella vera del server.
			local racer = finishShifts(firstCar, RaceConfig.MAX_CLICK_RARITY, false, hits)
			RaceMath.advance(racer.run, DURATION)
			if hits < shiftCount then
				-- La scintilla più fortunata possibile non basta.
				assert(RaceRules.decideLuck(racer, 0, 0.5).eventId ~= WORLD_END.id)
				continue
			end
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
			assert(math.abs(count - 1000) < 130, `{count} volte`)
		end
	end,

	["ogni cambio sbagliato abbassa il tetto della rarità"] = function()
		local previousRarity = 0
		for hits = 0, #bestCar.gearSeconds do
			local rarity =
				finishShifts(bestCar, RaceConfig.MAX_CLICK_RARITY, false, hits).run.rarity
			-- Sotto la quota minima il tetto è uno solo.
			local isBadRun = hits / #bestCar.gearSeconds < LuckConfig.BAD_RUN_HIT_SHARE
			assert(rarity > previousRarity or (isBadRun and hits > 0))
			previousRarity = rarity
		end
		assert(previousRarity == RaceConfig.MAX_CLICK_RARITY)
	end,

	["una corsa quasi tutta sbagliata non arriva a 100 metri, una precisa va lontano"] = function()
		math.randomseed(4)
		local badCount, farCount = 0, 0
		local badTotal, cleanTotal, cleanCount = 0, 0, 0
		for _, errorSeconds in { 0.3, 0.05 } do
			for _ = 1, RACES_PER_SKILL do
				local racer = playRace(firstCar, errorSeconds)
				local luckResult = RaceRules.decideLuck(racer, math.random(), math.random())
				if not luckResult then
					continue
				end
				if racer.run.hitCount <= 1 then
					badCount += 1
					badTotal += luckResult.distance
					farCount += if luckResult.distance >= 100 then 1 else 0
				elseif racer.run.hitCount == #firstCar.gearSeconds then
					cleanCount += 1
					cleanTotal += luckResult.distance
				end
			end
		end
		-- Resta fuori solo chi era già passato prima dell'ultimo errore.
		assert(farCount / badCount < 0.2, `{farCount} su {badCount} oltre i 100 metri`)
		assert(cleanTotal / cleanCount > 8 * badTotal / badCount)
	end,

	["ogni evento porta almeno alla distanza normale e più è raro più va lontano"] = function()
		for _, car in CarConfig.CAR_LIST do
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
		for _, event in LuckConfig.EVENTS do
			local previousDistance = 0
			for _, car in CarConfig.CAR_LIST do
				if car.tier >= event.minCarTier then
					local luckResult =
						RaceRules.decideLuck(finishShifts(car, event.minRarity, false), 0.5, 0.5)
					assert(luckResult.eventId == event.id, `{car.id} non riceve {event.id}`)
					assert(luckResult.distance > previousDistance, `{event.id}: {car.id}`)
					previousDistance = luckResult.distance
				end
			end
			assert(previousDistance > 0, `nessuna auto può avere {event.id}`)
		end
	end,

	["l'evento proprio capita solo con la sua auto, e un'auto migliore va più lontano"] = function()
		local previousDistance = 0
		for _, car in CarConfig.CAR_LIST do
			local ownEvent = LuckConfig.OWN_EVENTS[car.id]
			for carId, event in LuckConfig.OWN_EVENTS do
				local racer = finishShifts(car, event.minRarity, false)
				local luckResult = RaceRules.decideLuck(racer, 0.5, 0.5)
				assert((luckResult.eventId == event.id) == (carId == car.id), car.id)
				if event == ownEvent then
					assert(luckResult.distance > previousDistance, car.id)
					previousDistance = luckResult.distance
				end
			end
		end
	end,

	["gli eventi riservati non capitano alle auto di fascia più bassa"] = function()
		for _, car in CarConfig.CAR_LIST do
			local best = finishShifts(car, RaceConfig.MAX_CLICK_RARITY, false)
			local event = LuckConfig.getEvent(RaceRules.decideLuck(best, 0.5, 0.5).eventId)
			assert(event.minCarTier == car.tier, `{car.id}: {event.id}`)
			-- FINE DEL MONDO invece è di tutti.
			local lucky = finishShifts(car, RaceConfig.MIN_RARITY, false)
			assert(RaceRules.decideLuck(lucky, 0, 0.5).eventId == WORLD_END.id, car.id)
		end
	end,

	["solo FINE DEL MONDO porta la prima auto in fondo, qualunque sia la rarità"] = function()
		local lastZone = ZoneConfig.ZONES[#ZoneConfig.ZONES]
		local worst = finishShifts(firstCar, RaceConfig.MIN_RARITY, false)
		local worldEnd = RaceRules.decideLuck(worst, 0, 0)
		assert(worldEnd.eventId == WORLD_END.id and worldEnd.distance >= ROAD_LENGTH * 0.98)
		local best = finishShifts(firstCar, RaceConfig.MAX_CLICK_RARITY, false)
		local distance = RaceRules.decideLuck(best, LuckConfig.WORLD_END_CHANCE, 0.99).distance
		assert(ZoneConfig.getZoneAt(distance) ~= lastZone, `arriva a {distance}`)
	end,

	["l'arrivo di FINE DEL MONDO cambia ogni volta ma non con l'auto"] = function()
		local function getDistance(car, arrivalValue: number): number
			return RaceRules.decideLuck(finishShifts(car, 50, false), 0, arrivalValue).distance
		end
		assert(getDistance(firstCar, 0.2) < getDistance(firstCar, 0.8))
		assert(getDistance(firstCar, 0.5) == getDistance(bestCar, 0.5))
	end,

	["l'accelerazione è fluida, non torna indietro e finisce ai metri esatti"] = function()
		local upgrades = { BaseSpeed = 4, StartSpeed = 4, ShiftSpeed = 4 }
		local fullCar = UpgradeConfig.getUpgradedCar(bestCar, upgrades)
		for _, car in { firstCar, bestCar, fullCar } do
			for _, event in getAllEvents(car) do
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
					local topSpeed = 0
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
							-- Anche la frenata più brusca dura almeno dieci fotogrammi.
							local limit = math.max(40 + luckResult.distance / 50, topSpeed / 10)
							assert(math.abs(speed - previousSpeed) < limit, `{label}: strappo`)
						end
						previousDistance, previousSpeed = distance, speed
						topSpeed = math.max(topSpeed, speed)
					end
					assert(
						previousDistance <= ZoneConfig.LAST_STOP_METER,
						`{label}: esce dalla strada`
					)
					local official = RaceMath.getVisualDistance(run, RaceMath.getFinishSeconds(run))
					assert(math.abs(official - luckResult.distance) < 1e-6, label)
				end
			end
		end
	end,

	["il client arriva agli stessi metri, anche se la risposta è in ritardo"] = function()
		math.randomseed(3)
		for _, event in getAllEvents(bestCar) do
			for _, delaySeconds in { 0, 0.3, 2 } do
				local startResult = { rarity = 500, hasStarted = true, isBurned = false }
				local prediction = RacePrediction.new(firstCar, startResult)
				RacePrediction.confirmStart(prediction, 500, 0)
				local racer = startRacer(firstCar, 500)
				for gear = 1, #firstCar.gearSeconds do
					local clickSeconds = racer.run.gearStartSeconds
						+ RaceMath.getGearSeconds(racer.run)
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
		local lastShiftSeconds = DURATION - RaceConfig.LAST_SHIFT_BEFORE_FINISH_SECONDS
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

--!strict
-- Formule della gara, uguali su server e client. Modulo puro: tempi e click arrivano come parametri.

local LuckConfig = require("./LuckConfig")
local RaceConfig = require("./RaceConfig")
local Types = require("./Types")
local ZoneConfig = require("./ZoneConfig")

local STEP_SECONDS = 1 / 60
local KMH_PER_METER_PER_SECOND = 3.6
local TOTAL_STEPS = math.round(RaceConfig.DURATION_SECONDS / STEP_SECONDS)

local RaceMath = {
	STUDS_PER_METER = 3, -- provvisorio
}

local function stepRun(run: Types.Run)
	local previousSpeed = run.speed
	run.speed += (run.targetSpeed - run.speed) * STEP_SECONDS / RaceConfig.ACCELERATION_SECONDS
	run.distance += (previousSpeed + run.speed) / 2 * STEP_SECONDS
	run.stepCount += 1
end

local function advanceToStep(run: Types.Run, stepCount: number)
	while run.stepCount < stepCount do
		stepRun(run)
	end
end

-- Secondi di corsa "persi" ad accelerare in stepCount passi: chi parte da fermo e punta a 1 m/s
-- percorre la durata meno questo valore; chi va a 1 m/s e punta a 0 percorre proprio questo valore.
local function getCoastSeconds(stepCount: number): number
	local keptSpeed = 1 - STEP_SECONDS / RaceConfig.ACCELERATION_SECONDS
	return STEP_SECONDS * (1 + keptSpeed) / 2 * (1 - keptSpeed ^ stepCount) / (1 - keptSpeed)
end

-- Metri a cui punta la corsa con la rarità attuale.
local function getGoalDistance(run: Types.Run): number
	local distance = RaceMath.getRarityDistance(run.car, run.rarity)
	return if RaceMath.canShift(run) then distance * RaceConfig.PACE_BEFORE_LAST_SHIFT else distance
end

-- Lo scatto di una partenza o di un cambio riuscito. Non supera la velocità costante che basta per
-- arrivare alla meta: così si sente subito, ma non cambia i metri finali.
local function addSpeed(run: Types.Run, speedKmh: number)
	local secondsLeft = (TOTAL_STEPS - run.stepCount) * STEP_SECONDS
	local steadySpeed = (getGoalDistance(run) - run.distance) / secondsLeft
	local boostedSpeed = run.speed + speedKmh / KMH_PER_METER_PER_SECOND
	run.speed = math.max(run.speed, math.min(boostedSpeed, steadySpeed))
end

-- Sceglie la velocità che porta alla distanza della rarità attuale proprio allo scadere:
-- a fine corsa conta solo l'ultima rarità, non la strada fatta per arrivarci.
local function updateTargetSpeed(run: Types.Run)
	if not run.hasStarted then
		return
	end
	local stepsLeft = TOTAL_STEPS - run.stepCount
	local coastSeconds = getCoastSeconds(stepsLeft)
	local missingDistance = getGoalDistance(run) - run.distance - run.speed * coastSeconds
	run.targetSpeed = math.max(missingDistance / (stepsLeft * STEP_SECONDS - coastSeconds), 0)
end

local function clampRarity(rarity: number): number
	return math.clamp(rarity, RaceConfig.MIN_RARITY, RaceConfig.MAX_CLICK_RARITY)
end

-- Da 1 al momento esatto a 0 fuori portata.
local function getShiftPrecision(run: Types.Run, errorSeconds: number): number
	local rangeSeconds = RaceConfig.SHIFT_RANGE_SECONDS * run.shiftEase
	local closeness = math.clamp(1 - errorSeconds / rangeSeconds, 0, 1)
	return closeness ^ RaceConfig.SHIFT_SHARPNESS
end

-- Rarità dopo un cambio. score moltiplica la rarità di tutta la corsa: qui se ne applica la parte
-- che spetta a un solo cambio.
local function getShiftedRarity(run: Types.Run, score: number, luck: number): number
	return clampRarity(run.rarity * score ^ (1 / #run.car.gearSeconds) * luck)
end

-- Errore massimo, in secondi, di un cambio azzeccato: è il bordo della zona verde, dove guadagno e
-- perdita si annullano.
local function getGreenHalfSeconds(run: Types.Run): number
	local gain = math.log(RaceConfig.SHIFTS_MAX_GAIN)
	local loss = math.log(RaceConfig.SHIFTS_MAX_LOSS)
	local closeness = (loss / (gain + loss)) ^ (1 / RaceConfig.SHIFT_SHARPNESS)
	return (1 - closeness) * RaceConfig.SHIFT_RANGE_SECONDS * run.shiftEase
end

-- Secondi che servono a riempire il contagiri in una marcia iniziata a startSeconds. È la durata
-- scritta nell'auto, accorciata quanto basta perché, cliccando bene da qui in poi, l'ultima marcia
-- arrivi al limitatore in tempo.
local function getGearLength(car: Types.CarData, gear: number, startSeconds: number): number
	local plannedSeconds = 0
	for nextGear = gear, #car.gearSeconds do
		plannedSeconds += car.gearSeconds[nextGear]
	end
	local lastLimitSeconds = RaceConfig.DURATION_SECONDS
		- RaceConfig.LAST_SHIFT_BEFORE_FINISH_SECONDS
		- RaceConfig.LIMITER_SECONDS
	-- Ogni marcia prima dell'ultima si lascia un po' prima che sia piena.
	local savedSeconds = (#car.gearSeconds - gear) * RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
	local availableSeconds = lastLimitSeconds - startSeconds + savedSeconds
	return car.gearSeconds[gear] * math.min(availableSeconds / plannedSeconds, 1)
end

-- Secondi tra un click e il momento esatto della marcia attuale.
local function getShiftError(run: Types.Run, elapsedSeconds: number): number
	local idealSeconds = RaceMath.getGearSeconds(run) - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
	return math.abs(elapsedSeconds - run.gearStartSeconds - idealSeconds)
end

-- Com'è riuscito un cambio, e quanto era vicino al momento esatto: da 0 a 1.
local function getShiftQuality(run: Types.Run, errorSeconds: number): (Types.ClickQuality, number)
	local greenHalfSeconds = getGreenHalfSeconds(run)
	if errorSeconds > greenHalfSeconds then
		return "Miss", 0
	end
	local perfectSeconds = greenHalfSeconds * RaceConfig.PERFECT_ZONE_SHARE
	return if errorSeconds <= perfectSeconds then "Perfect" else "Good",
		1 - errorSeconds / greenHalfSeconds
end

-- Quanto dura la marcia attuale, fino al limitatore. Solo finché si può cambiare.
function RaceMath.getGearSeconds(run: Types.Run): number
	return getGearLength(run.car, run.gear, run.gearStartSeconds)
end

-- La quota di cambi azzeccati, da 0 a 1, che si può ancora raggiungere. A cambi finiti è quella vera.
function RaceMath.getBestHitShare(run: Types.Run): number
	local shiftCount = #run.car.gearSeconds
	if shiftCount == 0 then
		return 1
	end
	return (run.hitCount + shiftCount + 1 - run.gear) / shiftCount
end

-- errorSeconds è la distanza dal momento esatto; infinita se il cambio è automatico.
local function enterNextGear(
	run: Types.Run,
	shiftSeconds: number,
	rarity: number,
	errorSeconds: number
)
	local quality, closeness = getShiftQuality(run, errorSeconds)
	local isHit = quality ~= "Miss"
	if run.gear == #run.car.gearSeconds then
		run.finalStartRevs =
			math.min(RaceMath.getRevs(run, shiftSeconds), RaceConfig.MAX_FINAL_START_REVS)
	end
	run.gear += 1
	run.hitCount += if isHit then 1 else 0
	run.lastShiftQuality = quality
	run.lastShiftCloseness = closeness
	local hitEase = RaceConfig.LAST_SHIFT_EASE ^ (1 / math.max(#run.car.gearSeconds - 1, 1))
	local recovery = if run.hitCount == 0
		then RaceConfig.ALL_MISSED_EASE_RECOVERY
		else RaceConfig.MISS_EASE_RECOVERY
	local easeChange = if isHit then hitEase else hitEase ^ -recovery
	run.shiftEase = math.min(run.shiftEase * easeChange, RaceConfig.MAX_SHIFT_EASE)
	-- Ogni cambio sbagliato abbassa il tetto: gli eventi più potenti diventano impossibili.
	local maxRarity = LuckConfig.getMaxRarity(RaceMath.getBestHitShare(run), run.car)
	local minRarity = if run.hitCount > 0
		then RaceConfig.MIN_RARITY_AFTER_HIT
		else RaceConfig.MIN_RARITY
	run.rarity = math.clamp(rarity, minRarity, maxRarity)
	run.gearStartSeconds = shiftSeconds
	if isHit then
		addSpeed(run, run.car.shiftSpeedKmh)
	end
	updateTargetSpeed(run)
end

local function getStepCountAt(elapsedSeconds: number): number
	return math.min(math.floor(elapsedSeconds / STEP_SECONDS), TOTAL_STEPS)
end

-- Quanto la precisione moltiplica la fortuna: START_MAX_BOOST al momento esatto, 1 fuori portata.
local function getBoost(errorSeconds: number): number
	local closeness = math.clamp(1 - errorSeconds / RaceConfig.HOLD_RANGE_SECONDS, 0, 1)
	return RaceConfig.START_MAX_BOOST ^ (closeness ^ RaceConfig.BOOST_SHARPNESS)
end

function RaceMath.isEngineBurned(holdSeconds: number): boolean
	return holdSeconds >= RaceConfig.BURN_HOLD_SECONDS
end

-- Decide la partenza di chi tiene premuto: holdSeconds va dalla pressione al verde
-- (o al momento in cui il motore si brucia). Il rilascio dopo il verde non conta.
-- randomValue è un numero casuale tra 0 compreso e 1 escluso.
function RaceMath.judgeStart(holdSeconds: number, randomValue: number): Types.StartResult
	if RaceMath.isEngineBurned(holdSeconds) then
		return { rarity = RaceConfig.MIN_RARITY, hasStarted = false, isBurned = true }
	end
	local boost = getBoost(math.abs(holdSeconds - RaceConfig.IDEAL_HOLD_SECONDS))
	-- 1 / (1 - casuale) è quasi sempre piccolo e ogni tanto enorme: è la parte di fortuna.
	local score = boost / (1 - randomValue)
	local rarity = RaceConfig.MIN_RARITY * score ^ RaceConfig.RARITY_GROWTH
	return { rarity = clampRarity(rarity), hasStarted = true, isBurned = false }
end

-- Com'è riuscita la partenza di chi ha tenuto premuto fino al verde.
function RaceMath.getStartQuality(holdSeconds: number): Types.ClickQuality
	local errorSeconds = math.abs(holdSeconds - RaceConfig.IDEAL_HOLD_SECONDS)
	if errorSeconds > RaceConfig.GOOD_START_SECONDS then
		return "Miss"
	end
	return if errorSeconds <= RaceConfig.PERFECT_START_SECONDS then "Perfect" else "Good"
end

-- Partenza di chi al verde non sta tenendo premuto.
function RaceMath.getMissedStart(): Types.StartResult
	return { rarity = RaceConfig.MIN_RARITY, hasStarted = false, isBurned = false }
end

-- Metri che l'auto fa anche con la rarità più bassa, alla sua velocità base.
function RaceMath.getBaseDistance(car: Types.CarData): number
	return car.baseSpeedKmh / KMH_PER_METER_PER_SECOND * RaceConfig.DURATION_SECONDS
end

-- Metri a cui porta questa rarità, senza eventi. Sotto il potenziale crolla in fretta verso la distanza
-- base, così una corsa quasi tutta sbagliata si ferma presto; oltre cresce della stessa quantità ogni
-- volta che la rarità si moltiplica per 10.
function RaceMath.getRarityDistance(car: Types.CarData, rarity: number): number
	local minRarity = RaceConfig.MIN_RARITY
	local progress = math.log(rarity / minRarity)
		/ math.log(RaceConfig.RARITY_AT_POTENTIAL / minRarity)
	if progress >= 1 then
		return car.potential * progress
	end
	local baseDistance = RaceMath.getBaseDistance(car)
	return baseDistance + (car.potential - baseDistance) * progress ^ RaceConfig.BAD_RUN_SHARPNESS
end

function RaceMath.newRun(car: Types.CarData, startResult: Types.StartResult): Types.Run
	local run: Types.Run = {
		car = car,
		hasStarted = startResult.hasStarted,
		rarity = startResult.rarity,
		gear = 1,
		hitCount = 0,
		lastShiftQuality = "Miss",
		lastShiftCloseness = 0,
		shiftEase = 1,
		gearStartSeconds = 0,
		targetSpeed = 0,
		stepCount = 0,
		speed = 0,
		finalStartRevs = nil,
		distance = 0,
		luckBoost = nil,
	}
	if run.hasStarted then
		addSpeed(run, car.startSpeedKmh)
	end
	updateTargetSpeed(run)
	return run
end

-- true finché resta almeno un cambio da fare.
function RaceMath.canShift(run: Types.Run): boolean
	return run.hasStarted and run.gear <= #run.car.gearSeconds
end

-- Porta la corsa a elapsedSeconds dal verde, a passi fissi: il risultato non dipende dagli FPS.
-- Se il motore è rimasto troppo sul limitatore cambia marcia da sola.
function RaceMath.advance(run: Types.Run, elapsedSeconds: number)
	while RaceMath.canShift(run) do
		local autoShiftSeconds = run.gearStartSeconds
			+ RaceMath.getGearSeconds(run)
			+ RaceConfig.LIMITER_SECONDS
		if elapsedSeconds < autoShiftSeconds or autoShiftSeconds >= RaceConfig.DURATION_SECONDS then
			break
		end
		advanceToStep(run, getStepCountAt(autoShiftSeconds))
		enterNextGear(
			run,
			autoShiftSeconds,
			getShiftedRarity(run, 1 / RaceConfig.SHIFTS_MAX_LOSS, 1),
			math.huge
		)
	end
	if elapsedSeconds >= RaceConfig.DURATION_SECONDS then
		advanceToStep(run, TOTAL_STEPS)
	else
		advanceToStep(run, getStepCountAt(elapsedSeconds))
	end
end

-- Porta la corsa all'istante di un click e dice se conta: non conta a marce finite, a tempo scaduto
-- o troppo vicino al cambio precedente.
local function reachClick(run: Types.Run, elapsedSeconds: number): boolean
	RaceMath.advance(run, elapsedSeconds)
	return RaceMath.canShift(run)
		and elapsedSeconds < RaceConfig.DURATION_SECONDS
		and elapsedSeconds - run.gearStartSeconds >= RaceConfig.CLICK_LOCKOUT_SECONDS
end

-- Un click a elapsedSeconds dal verde. Restituisce false se non conta.
-- randomValue è tra 0 compreso e 1 escluso.
function RaceMath.shift(run: Types.Run, elapsedSeconds: number, randomValue: number): boolean
	if not reachClick(run, elapsedSeconds) then
		return false
	end
	local errorSeconds = getShiftError(run, elapsedSeconds)
	local precision = getShiftPrecision(run, errorSeconds)
	local score = RaceConfig.SHIFTS_MAX_GAIN ^ precision
		/ RaceConfig.SHIFTS_MAX_LOSS ^ (1 - precision)
	-- Di solito vale 1; in media un cambio per corsa è fortunato, e ogni tanto moltissimo. Dividere
	-- per il numero dei cambi rende la fortuna totale uguale con poche o con molte marce.
	local luck = math.max(1 / ((1 - randomValue) * #run.car.gearSeconds), 1)
	enterNextGear(
		run,
		elapsedSeconds,
		getShiftedRarity(run, score, luck ^ RaceConfig.RARITY_GROWTH),
		errorSeconds
	)
	return true
end

-- Come shift, ma con la rarità già decisa dal server. nil se il server non ha ancora risposto:
-- la marcia cambia subito e la rarità per ora resta quella di prima.
function RaceMath.replayShift(run: Types.Run, elapsedSeconds: number, rarity: number?): boolean
	if not reachClick(run, elapsedSeconds) then
		return false
	end
	enterNextGear(run, elapsedSeconds, rarity or run.rarity, getShiftError(run, elapsedSeconds))
	return true
end

-- Secondi dal verde a cui la corsa finisce: gli eventi più rari possono allungarla.
function RaceMath.getFinishSeconds(run: Types.Run): number
	return if run.luckBoost then run.luckBoost.finishSeconds else RaceConfig.DURATION_SECONDS
end

-- Secondi dal verde a cui l'auto è ferma.
function RaceMath.getStopSeconds(run: Types.Run): number
	return math.max(
		RaceConfig.DURATION_SECONDS + RaceConfig.BRAKE_SECONDS,
		RaceMath.getFinishSeconds(run)
	)
end

-- Secondi dal verde a cui si apre il paracadute. Le scene lunghe finiscono con l'auto già ferma: lì si
-- apre un po' prima, mentre rallenta. È solo aspetto: i metri non cambiano.
function RaceMath.getParachuteSeconds(run: Types.Run): number
	local finishSeconds = RaceMath.getFinishSeconds(run)
	if finishSeconds >= RaceConfig.DURATION_SECONDS + RaceConfig.BRAKE_SECONDS then
		return finishSeconds - RaceConfig.BRAKE_SECONDS / 2
	end
	return finishSeconds
end

-- Quanto sono saliti i giri dopo l'ultimo cambio: da 0 verso 1, sempre più piano.
function RaceMath.getFinalRise(secondsAfterShift: number): number
	return 1 - math.exp(-math.max(secondsAfterShift, 0) / RaceConfig.FINAL_REVS_SECONDS)
end

-- Quanto è pieno il contagiri, da 0 a 1. A 1 il motore batte sul limitatore.
function RaceMath.getRevs(run: Types.Run, elapsedSeconds: number): number
	if not RaceMath.canShift(run) then
		local startRevs = run.finalStartRevs or 0
		local rise = RaceMath.getFinalRise(elapsedSeconds - run.gearStartSeconds)
		return startRevs + (RaceConfig.FINAL_REVS - startRevs) * rise
	end
	return math.clamp((elapsedSeconds - run.gearStartSeconds) / RaceMath.getGearSeconds(run), 0, 1)
end

-- Zona verde del contagiri nella marcia attuale, da 0 a 1: dentro, anche senza fortuna, la rarità
-- sale. Il momento esatto è al centro. nil se non ci sono altri cambi.
function RaceMath.getGreenZone(run: Types.Run): (number?, number?)
	if not RaceMath.canShift(run) then
		return nil, nil
	end
	local halfSeconds = getGreenHalfSeconds(run)
	local gearSeconds = RaceMath.getGearSeconds(run)
	local idealSeconds = gearSeconds - RaceConfig.SHIFT_IDEAL_BEFORE_LIMIT_SECONDS
	return (idealSeconds - halfSeconds) / gearSeconds, (idealSeconds + halfSeconds) / gearSeconds
end

-- Istante, dal verde, dell'ultimo cambio se da qui in poi il giocatore non clicca più.
function RaceMath.getLastAutoShiftSeconds(run: Types.Run): number
	local shiftSeconds = run.gearStartSeconds
	for gear = run.gear, #run.car.gearSeconds do
		shiftSeconds += getGearLength(run.car, gear, shiftSeconds) + RaceConfig.LIMITER_SECONDS
	end
	return shiftSeconds
end

-- Dove porta un evento. normalDistance sono i metri della corsa senza evento; randomValue, tra 0
-- compreso e 1 escluso, sposta un po' l'arrivo di FINE DEL MONDO.
function RaceMath.getEventDistance(
	event: Types.LuckEvent,
	car: Types.CarData,
	rarity: number,
	normalDistance: number,
	randomValue: number
): number
	local minShare = LuckConfig.WORLD_END_MIN_SHARE
	local farthest = ZoneConfig.ROAD_LENGTH * minShare
	if event == LuckConfig.WORLD_END then
		local extraShare = (LuckConfig.WORLD_END_MAX_SHARE - minShare) * randomValue
		return farthest + ZoneConfig.ROAD_LENGTH * extraShare
	end
	local distance = RaceMath.getRarityDistance(car, rarity) * event.distanceFactor
	local slowdownStart = ZoneConfig.ROAD_LENGTH * LuckConfig.SLOWDOWN_SHARE
	if distance > slowdownStart then
		-- Si avvicina a farthest senza arrivarci: un tetto secco darebbe gli stessi metri a più auto.
		local range = farthest - slowdownStart
		distance = farthest - range * math.exp((slowdownStart - distance) / range)
	end
	return math.min(math.max(distance, normalDistance), ZoneConfig.LAST_STOP_METER)
end

-- Quanto dura la frenata per fermarsi entro maxDistance metri. Le auto più veloci frenano prima.
local function getBrakeSeconds(run: Types.Run, maxDistance: number): number
	-- Rallentando in modo costante si percorre velocità × tempo / 2.
	local shortestSeconds = 2 * maxDistance / math.max(run.speed, 1)
	return math.clamp(shortestSeconds, STEP_SECONDS, RaceConfig.BRAKE_SECONDS)
end

-- Distanza senza evento: aggiunge il pezzo tra un passo e l'altro e la frenata scenica finale.
local function getNormalDistance(
	run: Types.Run,
	elapsedSeconds: number,
	brakeSeconds: number
): number
	local secondsAfterFinish = elapsedSeconds - RaceConfig.DURATION_SECONDS
	if secondsAfterFinish >= 0 then
		local brakeTime = math.min(secondsAfterFinish, brakeSeconds)
		return run.distance + run.speed * (brakeTime - brakeTime ^ 2 / (2 * brakeSeconds))
	end
	local leftoverSeconds = elapsedSeconds - run.stepCount * STEP_SECONDS
	return run.distance + run.speed * math.clamp(leftoverSeconds, 0, STEP_SECONDS)
end

-- Aggiunge alla corsa l'accelerazione che la porta esattamente ai metri decisi dal server.
function RaceMath.applyLuck(run: Types.Run, luckResult: Types.LuckResult)
	local event = LuckConfig.getEvent(luckResult.eventId)
	if not event or not run.hasStarted then
		return
	end
	local finishedRun = table.clone(run)
	RaceMath.advance(finishedRun, RaceConfig.DURATION_SECONDS)
	local startSeconds = finishedRun.gearStartSeconds + event.suspenseSeconds
	local finishSeconds = math.max(startSeconds + event.sceneSeconds, RaceConfig.DURATION_SECONDS)
	-- Se la scena copre tutta la frenata, il motore si ferma al massimo all'arrivo dell'evento: oltre,
	-- la spinta dovrebbe tirare indietro l'auto. Altrimenti si frena dopo l'arrivo, dentro la strada.
	local coversBrake = finishSeconds >= RaceConfig.DURATION_SECONDS + RaceConfig.BRAKE_SECONDS
	local brakeSeconds = getBrakeSeconds(
		finishedRun,
		if coversBrake
			then luckResult.distance - finishedRun.distance
			else math.min(
				RaceConfig.MAX_BRAKE_DISTANCE,
				ZoneConfig.LAST_STOP_METER - luckResult.distance
			)
	)
	run.luckBoost = {
		brakeSeconds = brakeSeconds,
		startSeconds = startSeconds,
		finishSeconds = finishSeconds,
		bonusDistance = luckResult.distance
			- getNormalDistance(finishedRun, finishSeconds, brakeSeconds),
	}
end

-- I metri fatti dal solo motore, senza la spinta dell'evento.
function RaceMath.getMotorDistance(run: Types.Run, elapsedSeconds: number): number
	local boost = run.luckBoost
	local brakeSeconds = if boost
		then boost.brakeSeconds
		else getBrakeSeconds(run, RaceConfig.MAX_BRAKE_DISTANCE)
	return getNormalDistance(run, elapsedSeconds, brakeSeconds)
end

-- Distanza da disegnare. A getFinishSeconds è quella ufficiale, poi resta solo la frenata.
function RaceMath.getVisualDistance(run: Types.Run, elapsedSeconds: number): number
	local boost = run.luckBoost
	local normalDistance = RaceMath.getMotorDistance(run, elapsedSeconds)
	if not boost then
		return math.min(normalDistance, ZoneConfig.LAST_STOP_METER)
	end
	local progress = math.clamp(
		(elapsedSeconds - boost.startSeconds) / (boost.finishSeconds - boost.startSeconds),
		0,
		1
	)
	-- La spinta parte e finisce da zero: niente strappi.
	local distance = normalDistance + boost.bonusDistance * progress ^ 2 * (3 - 2 * progress)
	-- Nessuno supera la fine della strada, qualunque siano auto ed evento.
	return math.min(distance, ZoneConfig.LAST_STOP_METER)
end

-- Istante in cui si accende la prima luce: prima, tenere premuto non carica il motore.
function RaceMath.getLightsAt(greenAt: number): number
	return greenAt - RaceConfig.YELLOW_LIGHT_COUNT * RaceConfig.LIGHT_INTERVAL_SECONDS
end

-- Quante luci gialle sono accese quando mancano secondsToGreen secondi al verde.
function RaceMath.getLitYellowCount(secondsToGreen: number): number
	local lightCount = RaceConfig.YELLOW_LIGHT_COUNT
	local intervalsLeft = math.ceil(secondsToGreen / RaceConfig.LIGHT_INTERVAL_SECONDS)
	return math.clamp(lightCount + 1 - intervalsLeft, 0, lightCount)
end

-- Posizione sull'asse Z: la strada è centrata sull'origine e si corre verso -Z.
function RaceMath.getRoadZ(distance: number): number
	return (ZoneConfig.ROAD_LENGTH / 2 - distance) * RaceMath.STUDS_PER_METER
end

-- Posizione sull'asse X del centro di una corsia. La corsia 1 è la prima a sinistra.
function RaceMath.getLaneX(lane: number): number
	return (lane - (RaceConfig.LANE_COUNT + 1) / 2) * RaceConfig.LANE_WIDTH_STUDS
end

function RaceMath.getCenterLane(): number
	return math.ceil(RaceConfig.LANE_COUNT / 2)
end

-- La corsia del giocatore numero index, da 1: corsie vicine tra loro, più al centro possibile.
function RaceMath.getRacerLane(index: number, racerCount: number): number
	return math.ceil((RaceConfig.LANE_COUNT - racerCount) / 2) + index
end

return RaceMath

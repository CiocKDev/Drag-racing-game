--!strict
-- Il momento fortuna istante per istante: rallentatore, telecamera, numero che gira e pezzi delle scene.
-- Modulo puro; tutti gli istanti sono in secondi dal verde.

local LuckConfig = require("./LuckConfig")
local LuckSceneConfig = require("./LuckSceneConfig")
local RaceConfig = require("./RaceConfig")
local RaceMath = require("./RaceMath")
local Types = require("./Types")

local LuckMotion = {}

local function smooth(value: number): number
	local share = math.clamp(value, 0, 1)
	return share ^ 2 * (3 - 2 * share)
end

function LuckMotion.getScene(eventId: string): Types.LuckScene
	return LuckSceneConfig.SCENES[eventId] or LuckSceneConfig.DEFAULT_SCENE
end

-- Quando succede ogni cosa; nil finché si può ancora cambiare marcia o se l'auto non è partita.
function LuckMotion.getTimeline(run: Types.Run, luckResult: Types.LuckResult?): Types.LuckTimeline?
	if not run.hasStarted or RaceMath.canShift(run) then
		return nil
	end
	local shiftSeconds = run.gearStartSeconds
	local boost = run.luckBoost
	local event = luckResult and LuckConfig.getEvent(luckResult.eventId)
	if not boost or not event then
		-- Il server non ha ancora risposto: si aspetta, ma allo scadere l'auto è comunque al suo posto.
		local normalSeconds = RaceConfig.DURATION_SECONDS
		return {
			shiftSeconds = shiftSeconds,
			landSeconds = math.huge,
			releaseSeconds = normalSeconds - LuckSceneConfig.DEFAULT_SCENE.releaseSeconds,
			normalSeconds = normalSeconds,
			sceneStartSeconds = math.huge,
			sceneEndSeconds = math.huge,
			travelStartSeconds = math.huge,
			travelEndSeconds = math.huge,
			finishSeconds = normalSeconds,
			goalDistance = 0,
			landingMeters = 0,
		}
	end
	local scene = LuckMotion.getScene(event.id)
	local landSeconds = shiftSeconds + (scene.landSeconds or event.suspenseSeconds)
	local releaseSeconds = landSeconds + scene.holdSeconds
	local travel = scene.travel
	return {
		shiftSeconds = shiftSeconds,
		landSeconds = landSeconds,
		releaseSeconds = releaseSeconds,
		normalSeconds = releaseSeconds + scene.releaseSeconds,
		sceneStartSeconds = boost.startSeconds,
		-- Un viaggio dura fino all'arrivo, anche quando la corsa finisce dopo la scena.
		sceneEndSeconds = if travel
			then boost.finishSeconds
			else boost.startSeconds + event.sceneSeconds,
		look = scene.look,
		travelStartSeconds = if travel then boost.startSeconds + travel.introSeconds else math.huge,
		travelEndSeconds = if travel
			then boost.finishSeconds - travel.landingSeconds
			else math.huge,
		finishSeconds = boost.finishSeconds,
		goalDistance = if luckResult then luckResult.distance else 0,
		landingMeters = if travel then travel.landingMeters else 0,
		sky = scene.sky,
	}
end

-- Da 1, prima di releaseSeconds, a 0, quando tutto è tornato normale.
local function getSceneShare(timeline: Types.LuckTimeline, elapsedSeconds: number): number
	local releaseSeconds = timeline.releaseSeconds
	return 1 - smooth((elapsedSeconds - releaseSeconds) / (timeline.normalSeconds - releaseSeconds))
end

-- Quanta della strada fatta dall'ultimo cambio non si vede ancora: 0 è la posizione ufficiale.
function LuckMotion.getHold(timeline: Types.LuckTimeline?, elapsedSeconds: number): number
	if not timeline or elapsedSeconds < timeline.shiftSeconds then
		return 0
	end
	return LuckSceneConfig.SLOW_MOTION_HOLD * getSceneShare(timeline, elapsedSeconds)
end

-- Il rallentatore di un'auto. Restituisce i metri a cui disegnarla e quelli da aggiungere alla
-- correzione: ce ne sono solo se il rallentatore si interrompe, perché il server ha rifiutato il click.
function LuckMotion.slowDown(
	slowMotion: Types.SlowMotion,
	distance: number,
	hold: number
): (number, number)
	local anchor = slowMotion.anchor
	if hold <= 0 then
		local missing = if anchor then slowMotion.lag else 0
		slowMotion.anchor = nil
		slowMotion.lag = 0
		return distance - missing, -missing
	end
	local start = anchor or distance
	slowMotion.anchor = start
	slowMotion.lag = (distance - start) * hold
	return distance - slowMotion.lag, 0
end

-- Quanto la telecamera è vicina all'auto e quanto è passata davanti al cofano, da 0 a 1.
function LuckMotion.getCameraShares(
	timeline: Types.LuckTimeline?,
	elapsedSeconds: number
): (number, number)
	if not timeline then
		return 0, 0
	end
	local closeShare = smooth(
		(elapsedSeconds - timeline.shiftSeconds) / LuckSceneConfig.CLOSE_IN_SECONDS
	) * getSceneShare(timeline, elapsedSeconds)
	local hoodShare = if timeline.look == "Nitro"
		then smooth((elapsedSeconds - timeline.sceneStartSeconds) / LuckSceneConfig.HOOD_IN_SECONDS)
		else 0
	return closeShare, hoodShare
end

-- A che punto è il numero che gira, da 0 a 1, quando è fermo.
function LuckMotion.getSpinProgress(timeline: Types.LuckTimeline, elapsedSeconds: number): number
	if timeline.landSeconds == math.huge then
		return 0
	end
	return math.clamp(
		(elapsedSeconds - timeline.shiftSeconds) / (timeline.landSeconds - timeline.shiftSeconds),
		0,
		1
	)
end

function LuckMotion.getDigitCount(rarity: number): number
	return #string.format("%d", math.floor(rarity))
end

-- Il numero da mostrare mentre gira, dove randomValue va da 0 compreso a 1 escluso. Si allunga una cifra
-- alla volta e poi si ferma da sinistra. Non supera mai quello vero: prometterebbe un evento che non c'è.
function LuckMotion.getSpinRarity(rarity: number, progress: number, randomValue: number): number
	local final = math.floor(rarity)
	if progress >= 1 then
		return final
	end
	local finalCount = LuckMotion.getDigitCount(final)
	local firstCount = math.min(LuckSceneConfig.FIRST_DIGIT_COUNT, finalCount)
	local digitsShare = LuckSceneConfig.DIGITS_SHARE
	-- Le prime cifre arrivano in fretta, le ultime si fanno aspettare.
	local growth = 1 - (1 - math.min(progress / digitsShare, 1)) ^ 2
	local count = firstCount + math.floor((finalCount - firstCount) * growth)
	local lowest, highest = 10 ^ (count - 1), 10 ^ count - 1
	if count == finalCount then
		local lockedShare = math.max(progress - digitsShare, 0) / (1 - digitsShare)
		local scale = 10 ^ (finalCount - math.floor(finalCount * lockedShare))
		lowest = math.max(lowest, math.floor(final / scale) * scale)
		highest = final
	end
	lowest = math.min(math.max(lowest, RaceConfig.MIN_RARITY), highest)
	-- Con numeri enormi l'arrotondamento può superare il massimo.
	return math.min(math.floor(lowest + (highest - lowest + 1) * randomValue), highest)
end

-- Quanto resta fermo ogni numero prima del successivo.
function LuckMotion.getSpinInterval(progress: number): number
	local fastest = LuckSceneConfig.FAST_SPIN_SECONDS
	return fastest + (LuckSceneConfig.SLOW_SPIN_SECONDS - fastest) * progress ^ 2
end

-- Grandezza del numero, dove 1 è quella di partenza, e gradi di cui può tremare.
function LuckMotion.getSpinPose(digitCount: number): (number, number)
	local extraDigits = math.max(digitCount - LuckSceneConfig.FIRST_DIGIT_COUNT, 0)
	local shakingDigits = math.max(digitCount - LuckSceneConfig.SHAKE_FIRST_DIGIT_COUNT, 0)
	return 1 + LuckSceneConfig.DIGIT_GROWTH * extraDigits,
		LuckSceneConfig.SHAKE_DEGREES_PER_DIGIT * shakingDigits
end

-- Un pezzo di un nastro della raffica: dove sta rispetto all'asfalto sotto l'auto, di quanti radianti è
-- girato attorno a lei e la sua opacità; nil se non si vede. seconds parte dall'inizio della scena.
function LuckMotion.getGust(
	index: number,
	seconds: number,
	sceneSeconds: number
): (number?, number, number, number, number)
	if seconds < 0 or seconds > sceneSeconds then
		return nil, 0, 0, 0, 0
	end
	local arm = index % LuckSceneConfig.GUST_ARM_COUNT
	local piece = math.floor(index / LuckSceneConfig.GUST_ARM_COUNT)
	local progress = (
		piece / LuckSceneConfig.GUST_ARM_PIECES + seconds / LuckSceneConfig.GUST_LAP_SECONDS
	) % 1
	local turns = arm / LuckSceneConfig.GUST_ARM_COUNT + LuckSceneConfig.GUST_ARM_TURNS * progress
	local angle = turns * 2 * math.pi
	local radius = LuckSceneConfig.GUST_RADIUS
	local height = LuckSceneConfig.GUST_CENTER_HEIGHT + math.sin(angle) * radius
	-- Sotto l'asfalto non c'è niente.
	if height < 0.3 then
		return nil, 0, 0, 0, 0
	end
	local fade = math.min(seconds, sceneSeconds - seconds) / LuckSceneConfig.GUST_FADE_SECONDS
	return math.cos(angle) * radius,
		height,
		LuckSceneConfig.GUST_START_Z - LuckSceneConfig.GUST_TRAVEL_STUDS * progress,
		angle,
		-- Nasce e sparisce sfumando ai due capi.
		math.min(fade, 1) * math.sin(math.pi * progress) ^ 0.5
end

-- Quanto è lungo un pezzo di nastro e di quanti radianti sale mentre va avanti: così ognuno finisce dove
-- comincia il successivo.
function LuckMotion.getGustPiece(): (number, number)
	local pieces = LuckSceneConfig.GUST_ARM_PIECES
	local forward = LuckSceneConfig.GUST_TRAVEL_STUDS / pieces
	local around = LuckSceneConfig.GUST_ARM_TURNS
		* 2
		* math.pi
		* LuckSceneConfig.GUST_RADIUS
		/ pieces
	return math.sqrt(forward ^ 2 + around ^ 2), math.atan2(around, forward)
end

-- Una bombola che salta fuori dal cofano: grandezza, dove 0 è nascosta, e gradi di cui si inclina
-- indietro. Esce, passa un po' la misura giusta e torna.
function LuckMotion.getBottlePose(seconds: number, sceneSeconds: number): (number, number)
	if seconds <= 0 or seconds >= sceneSeconds then
		return 0, 0
	end
	local progress = math.min(seconds / LuckSceneConfig.BOTTLE_POP_SECONDS, 1) - 1
	local scale = 1 + 2.7 * progress ^ 3 + 1.7 * progress ^ 2
	scale *= math.min((sceneSeconds - seconds) / LuckSceneConfig.BOTTLE_HIDE_SECONDS, 1)
	return scale, LuckSceneConfig.BOTTLE_TILT_DEGREES * smooth(progress + 1)
end

return LuckMotion

--!strict
-- Formule di ciò che si vede e si sente a ogni click. Modulo puro; non decide nulla della corsa.

local FeedbackConfig = require("./FeedbackConfig")
local LuckConfig = require("./LuckConfig")
local RaceConfig = require("./RaceConfig")
local SoundConfig = require("./SoundConfig")
local Types = require("./Types")

local FeedbackMath = {}

-- Il numero da mostrare countSeconds dopo il cambio: parte veloce e rallenta sul valore nuovo.
-- Conta per moltiplicazioni, così si vedono allungarsi le cifre.
function FeedbackMath.getCountedRarity(
	fromRarity: number,
	toRarity: number,
	countSeconds: number
): number
	local progress = math.clamp(countSeconds / FeedbackConfig.COUNT_SECONDS, 0, 1)
	if progress >= 1 then
		return toRarity
	end
	return fromRarity * (toRarity / fromRarity) ^ (1 - (1 - progress) ^ 2)
end

-- Le monete da mostrare countSeconds dopo che sono cambiate, sempre intere.
function FeedbackMath.getCountedCoins(
	fromCoins: number,
	toCoins: number,
	countSeconds: number
): number
	local progress = math.clamp(countSeconds / FeedbackConfig.COINS_COUNT_SECONDS, 0, 1)
	return math.round(fromCoins + (toCoins - fromCoins) * (1 - (1 - progress) ^ 2))
end

-- Grandezza di una scritta che rimbalza: 1 è quella normale. isDrop se il valore è sceso.
function FeedbackMath.getBounceScale(bounceSeconds: number, isDrop: boolean): number
	local progress = math.clamp(bounceSeconds / FeedbackConfig.BOUNCE_SECONDS, 0, 1)
	local size = if isDrop then FeedbackConfig.DROP_SCALE else FeedbackConfig.BOUNCE_SCALE
	local swing = math.cos(progress * FeedbackConfig.BOUNCE_SWINGS * 2 * math.pi)
	return 1 + size * (1 - progress) ^ 3 * swing
end

-- Quanto la rarità è ancora lontana dal suo posto, in parti di schermo: sotto se sale, sopra se scende.
function FeedbackMath.getRarityLift(
	fromRarity: number,
	toRarity: number,
	countSeconds: number
): number
	local progress = math.clamp(countSeconds / FeedbackConfig.COUNT_SECONDS, 0, 1)
	return math.sign(toRarity - fromRarity) * FeedbackConfig.RARITY_LIFT * (1 - progress) ^ 2
end

-- Grandezza della fiammata di un cambio; 0 se non c'è. closeness va da 0 a 1, il momento esatto.
function FeedbackMath.getFlameScale(quality: Types.ClickQuality, closeness: number): number
	if quality == "Miss" then
		return 0
	elseif quality == "Perfect" then
		return FeedbackConfig.PERFECT_FLAME_SCALE
	end
	local smallest = FeedbackConfig.SMALL_FLAME_SCALE
	local share = math.clamp(closeness / (1 - RaceConfig.PERFECT_ZONE_SHARE), 0, 1)
	return smallest + (FeedbackConfig.MEDIUM_FLAME_SCALE - smallest) * share
end

-- Il gradino della scia per questa rarità, da 1.
function FeedbackMath.getTrailStage(rarity: number): number
	local stageIndex = 1
	for index, stage in FeedbackConfig.TRAIL_STAGES do
		if rarity >= stage.minRarity then
			stageIndex = index
		end
	end
	return stageIndex
end

-- Quanto si sente la velocità, da 0 a 1. Le auto più forti vanno decine di volte più veloci delle prime:
-- conta quante volte la velocità si moltiplica, così l'effetto cresce per tutte.
function FeedbackMath.getRush(speed: number): number
	local slowest = FeedbackConfig.RUSH_MIN_SPEED
	if speed <= slowest then
		return 0
	end
	return math.min(
		math.log(speed / slowest) / math.log(FeedbackConfig.RUSH_FULL_SPEED / slowest),
		1
	)
end

-- Quanto sono sfocate le ruote, da 0 a 1.
function FeedbackMath.getWheelBlur(speed: number): number
	local slowest = FeedbackConfig.WHEEL_BLUR_MIN_SPEED
	return math.clamp((speed - slowest) / (FeedbackConfig.WHEEL_BLUR_FULL_SPEED - slowest), 0, 1)
end

-- Lunghezza massima della scia in studs: cresce con il gradino della rarità e con la velocità.
function FeedbackMath.getTrailStuds(stageIndex: number, speed: number): number
	local shortest = FeedbackConfig.SLOW_TRAIL_SHARE
	local share = shortest
		+ (FeedbackConfig.FAST_TRAIL_SHARE - shortest) * FeedbackMath.getRush(speed)
	return FeedbackConfig.TRAIL_STAGES[stageIndex].maxStuds * share
end

-- true se l'avversario è davanti. leadMeters è il suo vantaggio; finché è piccolo resta com'era.
function FeedbackMath.isOpponentAhead(wasAhead: boolean, leadMeters: number): boolean
	if math.abs(leadMeters) < FeedbackConfig.OVERTAKE_MARGIN_METERS then
		return wasAhead
	end
	return leadMeters > 0
end

-- Il nome di chi si è appena superato scivola indietro, cioè verso il basso e verso il bordo. Distanza dal
-- centro e dall'alto in parti di schermo, grandezza e opacità.
function FeedbackMath.getOvertakePose(seconds: number): (number, number, number, number)
	local progress = math.clamp(seconds / FeedbackConfig.OVERTAKE_NAME_SECONDS, 0, 1)
	local slide = progress ^ 2
	return 0.2 + 0.14 * slide,
		0.46 + 0.3 * slide,
		0.8 + 0.6 * slide,
		math.min((1 - progress) / 0.3, 1)
end

-- Forza che resta di un colpo, da 1 a 0.
function FeedbackMath.getShakeStrength(shakeSeconds: number): number
	return (1 - math.clamp(shakeSeconds / FeedbackConfig.SHAKE_SECONDS, 0, 1)) ^ 2
end

-- Tono del click: sale di poco con la rarità, dello stesso intervallo ogni volta che si decuplica.
function FeedbackMath.getClickPitch(rarity: number): number
	local minRarity = RaceConfig.MIN_RARITY
	local progress = math.log(rarity / minRarity)
		/ math.log(LuckConfig.WORLD_END.minRarity / minRarity)
	local lowest = FeedbackConfig.MIN_CLICK_PITCH
	return lowest * (FeedbackConfig.MAX_CLICK_PITCH / lowest) ^ math.clamp(progress, 0, 1)
end

-- Volume e tono del motore mentre si tiene premuto; charge va da 0 a 1, dove si brucia.
function FeedbackMath.getChargeEngine(charge: number): (number, number)
	local amount = math.clamp(charge, 0, 1)
	local volume = FeedbackConfig.IDLE_ENGINE_VOLUME
	local pitch = FeedbackConfig.IDLE_ENGINE_PITCH
	return volume + (FeedbackConfig.CHARGED_ENGINE_VOLUME - volume) * amount,
		pitch + (FeedbackConfig.CHARGED_ENGINE_PITCH - pitch) * amount
end

-- Quanto cambia in ogni istante il tono di un motore che tossisce: 1 è quello normale. sputter va da 0 a 1.
function FeedbackMath.getSputter(sputter: number, seconds: number): number
	-- Tre onde con ritmi lontani tra loro: i colpi di tosse non sembrano regolari.
	local cough = math.sin(seconds * 31) * math.sin(seconds * 7.3) * math.sin(seconds * 2.1)
	return 1 - sputter * math.max(cough, 0)
end

-- Tono del motore in marcia; revs va da 0 a 1 come nel contagiri.
function FeedbackMath.getGearPitch(revs: number): number
	local lowest = FeedbackConfig.LOW_REVS_PITCH
	return lowest + (FeedbackConfig.HIGH_REVS_PITCH - lowest) * math.clamp(revs, 0, 1)
end

-- Tono dopo l'ultimo cambio: riparte da quello che aveva e sale; rise va da 0 a 1.
function FeedbackMath.getFinalPitch(startRevs: number, rise: number): number
	local startPitch = FeedbackMath.getGearPitch(startRevs)
	return startPitch + (FeedbackConfig.FINAL_ENGINE_PITCH - startPitch) * rise
end

-- Volume dell'accelerazione quando mancano secondsLeft secondi alla fine dell'audio.
function FeedbackMath.getGearVolume(secondsLeft: number): number
	return SoundConfig.EFFECTS.Gear.volume
		* math.clamp(secondsLeft / FeedbackConfig.GEAR_FADE_SECONDS, 0, 1)
end

return FeedbackMath

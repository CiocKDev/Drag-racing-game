--!strict
-- Formule di ciò che si vede e si sente a ogni click. Modulo puro; non decide nulla della corsa.

local FeedbackConfig = require("./FeedbackConfig")
local LuckConfig = require("./LuckConfig")
local RaceConfig = require("./RaceConfig")

local SEMITONES_PER_OCTAVE = 12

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

-- Grandezza di una scritta che rimbalza: 1 è quella normale. isDrop se il valore è sceso.
function FeedbackMath.getBounceScale(bounceSeconds: number, isDrop: boolean): number
	local progress = math.clamp(bounceSeconds / FeedbackConfig.BOUNCE_SECONDS, 0, 1)
	local size = if isDrop then FeedbackConfig.DROP_SCALE else FeedbackConfig.BOUNCE_SCALE
	local swing = math.cos(progress * FeedbackConfig.BOUNCE_SWINGS * 2 * math.pi)
	return 1 + size * (1 - progress) ^ 3 * swing
end

-- Forza che resta di un colpo, da 1 a 0.
function FeedbackMath.getShakeStrength(shakeSeconds: number): number
	return (1 - math.clamp(shakeSeconds / FeedbackConfig.SHAKE_SECONDS, 0, 1)) ^ 2
end

-- Altezza della nota di una rarità. Ogni volta che la rarità si moltiplica per 10 sale dello stesso
-- intervallo.
function FeedbackMath.getNotePitch(rarity: number): number
	local minRarity = RaceConfig.MIN_RARITY
	local progress = math.log(rarity / minRarity)
		/ math.log(LuckConfig.WORLD_END.minRarity / minRarity)
	local lowest = FeedbackConfig.MIN_NOTE_PITCH
	return lowest * (FeedbackConfig.MAX_NOTE_PITCH / lowest) ^ math.clamp(progress, 0, 1)
end

-- Altezza della nota che precede quella nuova: più bassa se la rarità sale, più alta se scende.
function FeedbackMath.getLeadPitch(fromRarity: number, toRarity: number): number
	local semitones = FeedbackConfig.NOTE_LEAD_SEMITONES * (if toRarity < fromRarity then 1 else -1)
	return FeedbackMath.getNotePitch(toRarity) * 2 ^ (semitones / SEMITONES_PER_OCTAVE)
end

-- Tono del motore; revs va da 0 a 1 come nel contagiri.
function FeedbackMath.getEnginePitch(revs: number): number
	local lowest = FeedbackConfig.MIN_ENGINE_PITCH
	return lowest + (FeedbackConfig.MAX_ENGINE_PITCH - lowest) * math.clamp(revs, 0, 1)
end

return FeedbackMath

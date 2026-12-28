-- Controlla numero che conta, rimbalzo, note e tono del motore.

local FeedbackConfig = require("../src/ReplicatedStorage/Shared/FeedbackConfig")
local FeedbackMath = require("../src/ReplicatedStorage/Shared/FeedbackMath")
local LuckConfig = require("../src/ReplicatedStorage/Shared/LuckConfig")
local RaceConfig = require("../src/ReplicatedStorage/Shared/RaceConfig")

local HIGHEST_RARITY = LuckConfig.WORLD_END.minRarity

local function assertCounts(fromRarity: number, toRarity: number)
	local previous = fromRarity
	for step = 0, 20 do
		local seconds = FeedbackConfig.COUNT_SECONDS * step / 20
		local shown = FeedbackMath.getCountedRarity(fromRarity, toRarity, seconds)
		if toRarity > fromRarity then
			assert(shown >= previous and shown <= toRarity, "il numero torna indietro")
		else
			assert(shown <= previous and shown >= toRarity, "il numero torna indietro")
		end
		previous = shown
	end
	assert(previous == toRarity, "il numero non arriva al valore esatto")
end

return {
	["il numero conta dal vecchio al nuovo valore senza tornare indietro"] = function()
		assertCounts(200, 12093)
		assertCounts(12093, 200)
		assertCounts(RaceConfig.MIN_RARITY, HIGHEST_RARITY)
		assertCounts(500, 500)
	end,

	["il numero finisce di contare prima di sparire e la scritta torna normale"] = function()
		assert(FeedbackConfig.COUNT_SECONDS < 1 and FeedbackConfig.BOUNCE_SECONDS < 1)
		for _, isDrop in { true, false } do
			assert(FeedbackMath.getBounceScale(FeedbackConfig.BOUNCE_SECONDS, isDrop) == 1)
			assert(FeedbackMath.getBounceScale(100, isDrop) == 1)
		end
		assert(FeedbackMath.getBounceScale(0, false) > 1, "se sale la scritta cresce")
		assert(FeedbackMath.getBounceScale(0, true) < 1, "se scende si restringe")
	end,

	["la nota sale con la rarità"] = function()
		local previous = 0
		local rarity = RaceConfig.MIN_RARITY
		while rarity <= HIGHEST_RARITY do
			local pitch = FeedbackMath.getNotePitch(rarity)
			assert(pitch > previous, `la nota non sale a {rarity}`)
			previous = pitch
			rarity *= 3
		end
		assert(previous <= FeedbackConfig.MAX_NOTE_PITCH)
	end,

	["la prima nota dice se la rarità sale o scende"] = function()
		assert(FeedbackMath.getLeadPitch(100, 110) < FeedbackMath.getNotePitch(110))
		assert(FeedbackMath.getLeadPitch(110, 100) > FeedbackMath.getNotePitch(100))
	end,

	["il motore sale con i giri"] = function()
		assert(FeedbackMath.getEnginePitch(0) == FeedbackConfig.MIN_ENGINE_PITCH)
		assert(FeedbackMath.getEnginePitch(0.5) > FeedbackMath.getEnginePitch(0.2))
		assert(math.abs(FeedbackMath.getEnginePitch(1) - FeedbackConfig.MAX_ENGINE_PITCH) < 1e-9)
	end,

	["lo scossone si spegne"] = function()
		assert(FeedbackMath.getShakeStrength(0) == 1)
		assert(FeedbackMath.getShakeStrength(FeedbackConfig.SHAKE_SECONDS) == 0)
		assert(FeedbackMath.getShakeStrength(math.huge) == 0)
	end,
}

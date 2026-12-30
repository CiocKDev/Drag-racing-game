-- Controlla linee di velocità, frammenti del cartello, monete, fuochi d'artificio e vento.

local FeedbackConfig = require("../src/ReplicatedStorage/Shared/FeedbackConfig")
local SpectacleMotion = require("../src/ReplicatedStorage/Shared/SpectacleMotion")

return {
	["le linee di velocità aumentano con la velocità e non coprono la corsia"] = function()
		local function countLines(strength: number): number
			local count = 0
			for index = 1, SpectacleMotion.LINE_COUNT do
				for step = 0, 40 do
					local x, y, _, length = SpectacleMotion.getSpeedLine(index, step / 7, strength)
					if x then
						assert(y > 0 and length > 0)
						assert(math.abs(x) > 7 or y > 12, "una linea copre l'auto")
						count += 1
					end
				end
			end
			return count
		end
		assert(countLines(0) == 0)
		assert(countLines(0.3) > 0 and countLines(1) > countLines(0.3))
	end,

	["i frammenti del cartello partono dal loro posto e si allontanano"] = function()
		for index = 1, SpectacleMotion.SHARD_COUNT do
			local startX = SpectacleMotion.getShard(index, 0)
			local endX, _, endZ = SpectacleMotion.getShard(index, SpectacleMotion.SHARD_SECONDS)
			assert(math.abs(endX) > math.abs(startX))
			-- Non devono arrivare alla telecamera, a 24 studs.
			assert(endZ < 20)
		end
	end,

	["le monete cadono fino a terra e nessuna resta in aria alla fine"] = function()
		local shown, lowest = 0, math.huge
		for index = 1, SpectacleMotion.COIN_COUNT do
			local isFalling, lastHeight = false, 0
			for step = 0, 600 do
				local seconds = SpectacleMotion.VICTORY_SECONDS * step / 600
				local x, y = SpectacleMotion.getCoin(index, seconds)
				if x then
					assert(y >= 0)
					shown += 1
					lowest = math.min(lowest, y)
				elseif isFalling then
					assert(lastHeight < 2, "una moneta sparisce a mezz'aria")
				end
				isFalling, lastHeight = x ~= nil, y
			end
			assert(SpectacleMotion.getCoin(index, SpectacleMotion.VICTORY_SECONDS + 0.01) == nil)
			assert(SpectacleMotion.getCoin(index, math.huge) == nil, "monete senza vittoria")
		end
		assert(shown > 0 and lowest < 1)
	end,

	["i fuochi d'artificio sono in ordine e finiscono con le monete"] = function()
		local previous = -1
		for _, firework in FeedbackConfig.FIREWORKS do
			assert(firework.seconds > previous and firework.y > 20)
			previous = firework.seconds
		end
		assert(previous < SpectacleMotion.VICTORY_SECONDS)
	end,

	["il vento piega i pali solo vicino all'auto e solo se va veloce"] = function()
		assert(SpectacleMotion.getWindDegrees(0, 0) == 0)
		assert(SpectacleMotion.getWindDegrees(0, 1) == SpectacleMotion.WIND_DEGREES)
		assert(SpectacleMotion.getWindDegrees(10, 1) > SpectacleMotion.getWindDegrees(30, 1))
		for _, meters in { -200, -25, 40, 200 } do
			assert(SpectacleMotion.getWindDegrees(meters, 1) == 0)
		end
	end,
}

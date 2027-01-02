-- Controlla che il paesaggio scorra piano quando l'auto va fortissimo, e sia fermo quando va piano.

local LandscapeMath = require("../src/ReplicatedStorage/Shared/LandscapeMath")

local FRAME_SECONDS = 1 / 60

return {
	["ad auto lenta il paesaggio sta fermo al suo posto"] = function()
		for _, speed in { 0, 30, LandscapeMath.EXACT_SPEED } do
			assert(LandscapeMath.getShownSpeed(speed) == speed)
			assert(LandscapeMath.advance(1234.5, speed * FRAME_SECONDS, FRAME_SECONDS) == 1234.5)
		end
	end,

	["ad auto veloce cresce senza strappi e non supera il massimo"] = function()
		local last = 0
		for speed = 1, 12000 do
			local shown = LandscapeMath.getShownSpeed(speed)
			assert(shown >= last and shown - last <= 1.0001, `a {speed}`)
			assert(shown <= speed and shown <= LandscapeMath.TOP_SPEED, `a {speed}`)
			last = shown
		end
		assert(last > LandscapeMath.TOP_SPEED * 0.99)
	end,

	["scivola di quanto manca alla velocità vera"] = function()
		local slip = 0
		for _ = 1, 60 do
			slip = LandscapeMath.advance(slip, 9000 * FRAME_SECONDS, FRAME_SECONDS)
		end
		assert(math.abs(9000 - slip - LandscapeMath.getShownSpeed(9000)) < 0.01, slip)
	end,

	["tornando indietro o senza tempo non si muove"] = function()
		assert(LandscapeMath.advance(50, -4000, FRAME_SECONDS) == 50)
		assert(LandscapeMath.advance(50, 4000, 0) == 50)
	end,
}

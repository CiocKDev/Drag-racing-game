-- Controlla i movimenti degli elementi ai lati della strada.

local SceneryMotion = require("../src/ReplicatedStorage/Shared/SceneryMotion")

return {
	["i tifosi non affondano mai e saltano davvero"] = function()
		local highest = 0
		for step = 0, 200 do
			local pose = SceneryMotion.getPose("Hop", step / 50, 0.3)
			assert(pose.y >= 0, `{pose.y}`)
			highest = math.max(highest, pose.y)
		end
		assert(highest > 1, `{highest}`)
	end,

	["ciò che oscilla passa dal centro e torna uguale da entrambi i lati"] = function()
		for _, motion in { "Swing", "Turn" } do
			local lowest, highest = 0, 0
			for step = 0, 3200 do
				local pose = SceneryMotion.getPose(motion, step / 100, 0)
				local degrees = pose.turnDegrees + pose.tiltDegrees
				lowest, highest = math.min(lowest, degrees), math.max(highest, degrees)
			end
			assert(highest > 1 and math.abs(highest + lowest) < 0.1, motion)
		end
	end,

	["il treno compare e sparisce lontano dalla strada"] = function()
		local lowest, highest = 0, 0
		for step = 0, 1000 do
			local x = SceneryMotion.getPose("Glide", step / 100, 0).x
			lowest, highest = math.min(lowest, x), math.max(highest, x)
		end
		assert(lowest < -400 and highest > 400, `{lowest}, {highest}`)
	end,

	["le insegne restano accese più che spente"] = function()
		local litCount = 0
		for step = 1, 1000 do
			if SceneryMotion.isLit(step / 100, 0) then
				litCount += 1
			end
		end
		assert(litCount > 600 and litCount < 1000, `{litCount}`)
	end,
}

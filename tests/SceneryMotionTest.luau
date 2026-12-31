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
		for _, motion in { "Swing", "Turn", "Rev" } do
			local lowest, highest = 0, 0
			for step = 0, 3200 do
				local pose = SceneryMotion.getPose(motion, step / 100, 0)
				local degrees = pose.turnDegrees + pose.tiltDegrees
				lowest, highest = math.min(lowest, degrees), math.max(highest, degrees)
			end
			assert(highest > 1 and math.abs(highest + lowest) < 0.1, motion)
		end
	end,

	["nessun movimento ha uno strappo, a parte il treno che ricomincia"] = function()
		for _, motion in
			{ "Hop", "Spin", "Swing", "Turn", "Roll", "Rev", "Bob", "Surge", "Splash", "Soar" }
		do
			local previous = SceneryMotion.getPose(motion, 0, 0.4)
			for step = 1, 4000 do
				local pose = SceneryMotion.getPose(motion, step / 200, 0.4)
				local degrees = pose.turnDegrees
					+ pose.tiltDegrees
					- previous.turnDegrees
					- previous.tiltDegrees
				-- Un giro completo riparte da zero senza che si veda.
				degrees = math.abs((degrees + 180) % 360 - 180)
				assert(degrees < 3 and math.abs(pose.y - previous.y) < 0.2, `{motion}: {step}`)
				previous = pose
			end
		end
	end,

	["gli spruzzi saltano, poi restano giù più di un secondo, senza mai affondare"] = function()
		local highest, restingSteps = 0, 0
		for step = 0, 279 do
			local y = SceneryMotion.getPose("Splash", step / 100, 0).y
			assert(y >= 0, `{y}`)
			highest = math.max(highest, y)
			restingSteps += if y < 0.01 then 1 else 0
		end
		assert(highest > 10 and restingSteps > 100, `{highest}, {restingSteps}`)
	end,

	["le onde vanno e vengono attorno al loro posto e non si alzano mai sopra il modello"] = function()
		local lowest, highest = 0, 0
		for step = 0, 900 do
			local pose = SceneryMotion.getPose("Surge", step / 100, 0)
			lowest, highest = math.min(lowest, pose.x), math.max(highest, pose.x)
			assert(pose.y <= 0, `{pose.y}`)
		end
		assert(highest > 5 and math.abs(highest + lowest) < 0.1, `{lowest}, {highest}`)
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

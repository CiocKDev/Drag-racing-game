-- Lo sfondo lontano delle zone e il traguardo che si vede da tutta la zona.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local HorizonMath = require("../src/ReplicatedStorage/Shared/HorizonMath")
local SceneryMotion = require("../src/ReplicatedStorage/Shared/SceneryMotion")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local FOLDER = "src/ReplicatedStorage/Assets/ZoneHorizons"
local STUDS_PER_MODULE = 300
-- Fin qui dal centro arrivano la terra e i modelli di ZoneModules.
local GROUND_HALF_WIDTH = 500
local MAX_PARTS = 260

local function load(name: string): any
	local path = `{FOLDER}/{name}.rbxm`
	assert(fs.isFile(path), `manca {path}`)
	local model = roblox.deserializeModel(fs.readFile(path))[1]
	assert(model.Name == name and model.PrimaryPart, name)
	assert(model.PrimaryPart.CFrame.Position.Magnitude < 0.01, `{name}: pivot spostato`)
	return model
end

local function checkParts(model: any, check: ((part: any) -> ())?)
	local partCount = 0
	for _, instance in model:GetDescendants() do
		assert(not instance:IsA("LuaSourceContainer"), model.Name)
		local motion = instance:GetAttribute("Motion")
		assert(not motion or SceneryMotion.isKnown(motion), `{model.Name}: {motion}`)
		if instance:IsA("BasePart") then
			partCount += 1
			local size = instance.Size
			assert(math.max(size.X, size.Y, size.Z) <= 2048, `{model.Name}: {instance.Name}`)
			assert(instance.Anchored and not instance.CanCollide, `{model.Name}: {instance.Name}`)
			assert(not instance.CanQuery and not instance.CanTouch, instance.Name)
			if check and instance.Name ~= "Root" then
				check(instance)
			end
		end
	end
	assert(partCount <= MAX_PARTS, `{model.Name}: {partCount} pezzi`)
end

return {
	["lo sfondo lontano ha i suoi modelli e non copre la strada"] = function()
		for _, zone in ZoneConfig.ZONES do
			local horizon = zone.horizon
			if horizon then
				-- Ogni posto tiene sempre lo stesso modello: devono bastare per tutti.
				assert(HorizonMath.CHUNK_COUNT % #horizon.modules == 0, zone.id)
				for _, name in horizon.modules do
					local model = load(name)
					local length = HorizonMath.CHUNK_LENGTH / ZoneConfig.MODULE_LENGTH
					assert(model:GetAttribute("LengthStuds") == length * STUDS_PER_MODULE, name)
					checkParts(model, function(part)
						local size = part.Size
						local reach = math.sqrt(size.X ^ 2 + size.Y ^ 2 + size.Z ^ 2) / 2
						assert(
							part.Name == "Sea"
								or math.abs(part.CFrame.Position.X) - reach
									> GROUND_HALF_WIDTH - 100,
							`{name}: {part.Name} troppo vicino`
						)
					end)
				end
				checkParts(load(horizon.goal))
			end
		end
	end,

	["i tratti si susseguono dall'inizio della zona"] = function()
		local zoneIndex = #ZoneConfig.ZONES
		local start = ZoneConfig.getZoneStart(zoneIndex)
		assert(HorizonMath.getChunkIndex(zoneIndex, start) == 0)
		for index = 0, 30 do
			local meter = HorizonMath.getChunkStart(zoneIndex, index)
			assert(HorizonMath.getChunkIndex(zoneIndex, meter) == index)
			assert(HorizonMath.getChunkIndex(zoneIndex, meter - 1) == index - 1)
		end
	end,

	["un tratto nuovo nasce sommerso e quando è il penultimo è già emerso"] = function()
		local newest = (HorizonMath.CHUNK_COUNT - 1) * HorizonMath.CHUNK_LENGTH
		assert(HorizonMath.getSunkStuds(newest) > 2000, "si vedrebbe comparire")
		assert(HorizonMath.getSunkStuds(newest - HorizonMath.CHUNK_LENGTH) == 0)
		assert(HorizonMath.getSunkStuds(-HorizonMath.CHUNK_LENGTH) == 0)
	end,

	["il traguardo si avvicina sempre, senza salti, e da vicino è al suo posto vero"] = function()
		local farthest = 40000
		local previous = HorizonMath.getGoalStuds(farthest, farthest)
		assert(previous < 7000, "non si vedrebbe")
		for real = farthest - 10, 0, -10 do
			local shown = HorizonMath.getGoalStuds(real, farthest)
			assert(shown < previous and previous - shown <= 10.001, `a {real}`)
			previous = shown
		end
		assert(HorizonMath.getGoalStuds(1200, farthest) == 1200)
		assert(HorizonMath.getGoalStuds(0, farthest) == 0)
		-- Una zona corta non ha bisogno di accorciare niente.
		assert(HorizonMath.getGoalStuds(5000, 6000) == 5000)
	end,
}

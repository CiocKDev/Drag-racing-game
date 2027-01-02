-- L'attrazione di ogni zona (GDD 6.3): c'è, si fa in tempo a vederla e non tocca né la strada né altro.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local AttractionMath = require("../src/ReplicatedStorage/Shared/AttractionMath")
local HorizonMath = require("../src/ReplicatedStorage/Shared/HorizonMath")
local LandscapeMath = require("../src/ReplicatedStorage/Shared/LandscapeMath")
local SoundConfig = require("../src/ReplicatedStorage/Shared/SoundConfig")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

local FOLDER = "src/ReplicatedStorage/Assets/ZoneAttractions"
local STUDS_PER_METER = 3
local MAX_PARTS = 150
-- Gli stessi limiti di AGENTS.md: qui passano auto e telecamera.
local CLEAR_HALF_WIDTH = 38
local CLEAR_HEIGHT = 40
-- Zone fatte prima della regola: le recupera il punto 5.14. Nessuna zona nuova va aggiunta qui.
local WITHOUT_ATTRACTION = { NeonCity = true, TropicalBeach = true }

local function forEachAttraction(check: (attraction: any, zone: any) -> ())
	local count = 0
	for _, zone in ZoneConfig.ZONES do
		if zone.attraction then
			check(zone.attraction, zone)
			count += 1
		end
	end
	assert(count > 0, "Nessuna attrazione")
end

local function load(zoneId: string): any
	local path = `{FOLDER}/{zoneId}.rbxm`
	assert(fs.isFile(path), `manca {path}`)
	return roblox.deserializeModel(fs.readFile(path))[1]
end

-- Dove sta il modello che si muove, rispetto al posto dell'attrazione.
local function getPlacement(motion: string, progress: number): any
	local pose = AttractionMath.getPose(motion, progress)
	return CFrame.new(pose.x, pose.y, pose.z)
		* CFrame.Angles(0, math.rad(pose.turnDegrees), 0)
		* CFrame.Angles(math.rad(pose.pitchDegrees), 0, 0)
		* CFrame.Angles(0, 0, math.rad(pose.rollDegrees))
end

-- Il punto più basso di un pezzo tra quelli sopra la strada, nil se non ce ne sono. Un pezzo lungo e
-- inclinato può avere la coda a terra, di lato, e il resto in alto: si guardano molti suoi punti.
local function getLowestOverRoad(cframe: any, size: any): number?
	local lowest: number? = nil
	for stepX = -6, 6 do
		for stepY = -1, 1 do
			for stepZ = -12, 12 do
				local offset = Vector3.new(stepX / 12, stepY / 2, stepZ / 24)
				local point = (cframe * CFrame.new(size * offset)).Position
				if math.abs(point.X) <= CLEAR_HALF_WIDTH then
					lowest = math.min(lowest or point.Y, point.Y)
				end
			end
		end
	end
	return lowest
end

return {
	["ogni zona con i suoi moduli ha l'attrazione"] = function()
		for _, zone in ZoneConfig.ZONES do
			if zone.modules then
				local isExempt = WITHOUT_ATTRACTION[zone.id] == true
				assert((zone.attraction == nil) == isExempt, zone.id)
			end
		end
	end,

	["movimento, suono e posti sono validi"] = function()
		forEachAttraction(function(attraction, zone)
			assert(AttractionMath.isKnown(attraction.motion), `{zone.id}: {attraction.motion}`)
			assert(SoundConfig.ATTRACTIONS[attraction.sound], `{zone.id}: {attraction.sound}`)
			assert(attraction.seconds > 0 and attraction.pauseSeconds > 0, zone.id)
			assert(attraction.firstMeter >= 0, zone.id)
			assert(attraction.everyMeters > 0, zone.id)
		end)
	end,

	["entrando in una zona la prima è già alla distanza giusta"] = function()
		forEachAttraction(function(attraction, zone)
			local entry = AttractionMath.getEntryMeter(attraction)
			assert(entry >= 0, zone.id)
			local place = AttractionMath.getNextPlace(attraction, entry, zone.length)
			assert(place, `{zone.id}: non parte`)
			local ahead = AttractionMath.getMeter(attraction, place) - entry
			assert(math.abs(ahead - attraction.aheadMeters) < 0.01, `{zone.id}: a {ahead} m`)
			-- Alla fine della zona non parte più: il traguardo resta libero.
			assert(not AttractionMath.getNextPlace(attraction, entry, 500), zone.id)
		end)
	end,

	["a ogni velocità c'è il tempo di vederla tutta davanti a sé"] = function()
		forEachAttraction(function(attraction, zone)
			local entry = AttractionMath.getEntryMeter(attraction)
			for _, speed in { 20, 150, 900, 4000, 10000 } do
				local distance, slip = 0, 0
				for _ = 1, math.ceil(attraction.seconds * 60) do
					distance += speed / 60
					slip = LandscapeMath.advance(slip, speed / 60, 1 / 60)
				end
				local left = attraction.aheadMeters - (distance - slip)
				assert(left > 300, `{zone.id}: a {speed} m/s, dal metro {entry}, resta {left}`)
			end
		end)
	end,

	["il movimento finisce e ogni momento scatta una volta sola"] = function()
		forEachAttraction(function(attraction, zone)
			for _, moment in attraction.soundMoments do
				local count, last, faded = 0, -1, 0
				for frame = 0, math.ceil((attraction.seconds + attraction.pauseSeconds) * 60) do
					local progress
					progress, faded = AttractionMath.getProgress(attraction, frame / 60)
					assert(progress >= last and faded >= 0 and faded <= 1, zone.id)
					if AttractionMath.hasReached(last, progress, moment) then
						count += 1
					end
					last = progress
				end
				assert(faded == 1 and count == 1, `{zone.id}: {moment} scatta {count} volte`)
			end
		end)
	end,

	["uno schizzo sale, ricade e sparisce"] = function()
		assert(AttractionMath.getJump(0.1, 0.2) == nil and AttractionMath.getJump(0.9, 0.2) == nil)
		local share, lift = AttractionMath.getJump(0.33, 0.2)
		assert(share and math.abs(share - 0.5) < 0.01 and lift > 0.99)
	end,

	["lo sfondo lontano lascia libero il passaggio"] = function()
		forEachAttraction(function(attraction, zone)
			if not zone.horizon then
				return
			end
			local mover = load(zone.id):FindFirstChild("Mover")
			local pivot = mover.PrimaryPart.CFrame
			-- Punti lungo i pezzi grandi del modello che si muove, in volo in tutti e due i versi.
			local points = {}
			for step = 0, 30 do
				local placement = getPlacement(attraction.motion, step / 30) * pivot:Inverse()
				for _, part in mover:GetChildren() do
					if part:IsA("MeshPart") then
						for stepZ = -2, 2 do
							local offset = CFrame.new(0, 0, part.Size.Z * stepZ / 5)
							table.insert(points, (placement * part.CFrame * offset).Position)
						end
					end
				end
			end
			assert(#points > 300, zone.id)
			local every = attraction.everyMeters / HorizonMath.CHUNK_LENGTH
			assert(every % 1 == 0 and HorizonMath.CHUNK_COUNT % every == 0, zone.id)
			local first = HorizonMath.getChunkIndex(attraction.firstMeter)
			local inside = attraction.firstMeter - HorizonMath.getChunkStart(first)
			for chunk = first, HorizonMath.CHUNK_COUNT - 1, every do
				local name = zone.horizon.modules[chunk % #zone.horizon.modules + 1]
				local path = `src/ReplicatedStorage/Assets/ZoneHorizons/{name}.rbxm`
				local model = roblox.deserializeModel(fs.readFile(path))[1]
				for _, part in model:GetDescendants() do
					local isLake = part.Name == "Sea"
						or part.Name == "Lake"
						or part.Name == "LakeCloud"
					if part:IsA("BasePart") and part.Name ~= "Root" and not isLake then
						local half = part.Size / 2
						for turn = 0, 1 do
							local place = CFrame.new(0, 0, -inside * STUDS_PER_METER)
								* CFrame.Angles(0, turn * math.pi, 0)
							local toPart = part.CFrame:Inverse() * place
							for _, point in points do
								local near = toPart * point
								assert(
									math.abs(near.X) > half.X + 40
										or math.abs(near.Y) > half.Y + 40
										or math.abs(near.Z) > half.Z + 40,
									`{name}: {part.Name} in mezzo al salto`
								)
							end
						end
					end
				end
			end
		end)
	end,

	["il modello ha ciò che serve a ZoneAttraction"] = function()
		forEachAttraction(function(_, zone)
			local model = load(zone.id)
			assert(model.Name == zone.id and model.PrimaryPart, zone.id)
			assert(model.PrimaryPart.CFrame.Position.Magnitude < 0.01, `{zone.id}: pivot spostato`)
			local mover = model:FindFirstChild("Mover")
			assert(mover and mover.PrimaryPart, `{zone.id}: manca Mover`)
			local partCount, burstCount = 0, 0
			for _, instance in model:GetDescendants() do
				assert(not instance:IsA("LuaSourceContainer"), zone.id)
				if instance:IsA("BasePart") then
					partCount += 1
					assert(
						instance.Anchored
							and not instance.CanCollide
							and not instance.CanQuery
							and not instance.CanTouch,
						`{zone.id}: {instance.Name}`
					)
				elseif instance:IsA("ParticleEmitter") then
					burstCount += 1
					local moment = instance:GetAttribute("BurstAt")
					assert(moment and moment >= 0 and moment <= 1, `{zone.id}: {instance.Name}`)
					assert(instance:GetAttribute("BurstCount") > 0, zone.id)
					assert(instance.LockedToPart and not instance.Enabled, zone.id)
				end
			end
			assert(partCount <= MAX_PARTS, `{zone.id}: {partCount} pezzi`)
			assert(burstCount > 0, `{zone.id}: manca l'effetto`)
		end)
	end,

	["niente scende sulla strada, per tutto il movimento"] = function()
		forEachAttraction(function(attraction, zone)
			local model = load(zone.id)
			local mover = model:FindFirstChild("Mover")
			local pivot = mover.PrimaryPart.CFrame
			local closest = math.huge
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") and part.Name ~= "Root" and part.Parent ~= mover then
					local lowest = getLowestOverRoad(part.CFrame, part.Size)
					assert(not lowest or lowest > CLEAR_HEIGHT, `{zone.id}: {part.Name}`)
					local length = part:GetAttribute("JumpLength")
					if length then
						local landing = (part.CFrame * CFrame.new(0, 0, -length)).Position
						local reach = part.Size.Magnitude / 2
						assert(math.abs(landing.X) - reach > CLEAR_HALF_WIDTH, `{zone.id}: schizzo`)
					end
				end
			end
			for step = 0, 60 do
				local placement = getPlacement(attraction.motion, step / 60)
				for _, part in mover:GetChildren() do
					-- Le forme tonde stanno ben dentro la loro scatola: la si controlla un po' più stretta.
					local size = part.Size * Vector3.new(0.85, 0.85, 0.85)
					local lowest =
						getLowestOverRoad(placement * pivot:Inverse() * part.CFrame, size)
					if lowest then
						closest = math.min(closest, lowest)
						assert(lowest > CLEAR_HEIGHT, `{zone.id}: {part.Name} a {lowest} studs`)
					end
				end
			end
			assert(closest < math.huge, `{zone.id}: non passa mai sopra la strada`)
		end)
	end,
}

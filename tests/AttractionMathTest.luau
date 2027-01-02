-- L'attrazione di ogni zona (GDD 6.3): c'è, si vede a ogni velocità e non tocca mai la strada.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local AttractionMath = require("../src/ReplicatedStorage/Shared/AttractionMath")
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

local function forEachAttraction(check: (attraction: any, zone: any, zoneIndex: number) -> ())
	local count = 0
	for zoneIndex, zone in ZoneConfig.ZONES do
		if zone.attraction then
			check(zone.attraction, zone, zoneIndex)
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
		forEachAttraction(function(attraction, zone, zoneIndex)
			assert(AttractionMath.isKnown(attraction.motion), `{zone.id}: {attraction.motion}`)
			assert(SoundConfig.ATTRACTIONS[attraction.sound], `{zone.id}: {attraction.sound}`)
			assert(attraction.seconds > 0 and attraction.pauseSeconds > 0, zone.id)
			local reachMeters = AttractionMath.REACH_STUDS / STUDS_PER_METER
			-- Mai due insieme, e mai fuori dalla zona o dove la strada si dissolve.
			assert(attraction.firstMeter >= reachMeters, zone.id)
			assert(attraction.everyMeters > reachMeters, zone.id)
			local last = AttractionMath.getMeter(attraction, zoneIndex, attraction.count)
			local zoneEnd = ZoneConfig.getZoneStart(zoneIndex) + zone.length
			assert(last < math.min(zoneEnd, ZoneConfig.DISSOLVE_START_METER) - 100, zone.id)
		end)
	end,

	["si sceglie sempre la prossima non ancora superata"] = function()
		forEachAttraction(function(attraction, zone, zoneIndex)
			local first = AttractionMath.getMeter(attraction, zoneIndex, 1)
			assert(AttractionMath.getNextPlace(attraction, zoneIndex, first - 600) == 1, zone.id)
			assert(AttractionMath.getNextPlace(attraction, zoneIndex, first - 1) == 1, zone.id)
			for place = 1, attraction.count do
				local meter = AttractionMath.getMeter(attraction, zoneIndex, place)
				local expected = if place < attraction.count then place + 1 else nil
				assert(
					AttractionMath.getNextPlace(attraction, zoneIndex, meter + 1) == expected,
					zone.id
				)
			end
		end)
	end,

	["chi va piano la trova ferma al suo posto, chi va forte la vede per qualche secondo"] = function()
		local attraction: any = { keepsPace = true }
		for _, speed in { 20, 150, 900, 4000 } do
			local seconds, last = 0, math.huge
			while true do
				local real = AttractionMath.REACH_STUDS - speed * STUDS_PER_METER * seconds
				local ahead = AttractionMath.getAheadStuds(attraction, real, seconds)
				assert(ahead <= last and ahead >= real, `a {speed} m/s torna indietro`)
				if speed == 20 then
					assert(ahead == real, "accompagna anche chi va piano")
				end
				if ahead <= 0 then
					break
				end
				last = ahead
				seconds += 1 / 60
			end
			assert(seconds >= AttractionMath.PACE_SECONDS - 0.02, `a {speed} m/s: {seconds} s`)
		end
		attraction.keepsPace = false
		assert(AttractionMath.getAheadStuds(attraction, 300, 0) == 300)
	end,

	["il movimento si ripete e ogni momento scatta una volta per giro"] = function()
		forEachAttraction(function(attraction, zone)
			for _, moment in attraction.soundMoments do
				local count, last = 0, -1
				local cycleSeconds = attraction.seconds + attraction.pauseSeconds
				for frame = 0, math.floor(cycleSeconds * 3 * 60) - 1 do
					local progress, faded = AttractionMath.getProgress(attraction, frame / 60)
					assert(progress >= 0 and progress <= 1 and faded >= 0 and faded <= 1, zone.id)
					if AttractionMath.hasReached(last, progress, moment) then
						count += 1
					end
					last = progress
				end
				assert(count == 3, `{zone.id}: {moment} scatta {count} volte in 3 giri`)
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
				end
			end
			for step = 0, 60 do
				local pose = AttractionMath.getPose(attraction.motion, step / 60)
				local placement = CFrame.new(pose.x, pose.y, pose.z)
					* CFrame.Angles(0, math.rad(pose.turnDegrees), 0)
					* CFrame.Angles(math.rad(pose.pitchDegrees), 0, 0)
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

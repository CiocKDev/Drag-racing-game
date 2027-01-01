-- Costruisce con blocchi semplici i moduli della Spiaggia Tropicale, sempre uguali a ogni lancio:
--   lune run scripts/costruisci-spiaggia
-- Scrive src/ReplicatedStorage/Assets/ZoneModules/TropicalBeach<NN>.rbxm e la versione semplificata
-- Assets/MapLOD/TropicalBeach.rbxm. A sinistra c'è sempre il mare, a destra la passeggiata. I modelli di
-- Vector arrivano da prepara-zona: finché mancano il loro posto resta vuoto. Misure: AGENTS.md.

local roblox = require("@lune/roblox")

local blocks = require("./blocchi-zona")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Enum = roblox.Enum
local addPart, addBlob, addPole = blocks.addPart, blocks.addBlob, blocks.addPole
local addMovingGroup, setMotion = blocks.addMovingGroup, blocks.setMotion
local random, pick = blocks.random, blocks.pick

local ZONE_ID = "TropicalBeach"
local FOLDER = "src/ReplicatedStorage/Assets"
local LENGTH = 300
local MODULE_COUNT = 20
local SEA, SHORE = -1, 1
-- Distanze dal centro della strada.
local SIDEWALK_START, FRONT_START, MIDDLE_START, FAR_START = 41, 62, 150, 300
local WATERLINE = 104
local SEA_WIDTH = 1400
local SEA_TOP = 0.3

local TURQUOISE, DEEP, FOAM = "#25C9D0", "#1597C4", "#F4FFFF"
local CORAL, YELLOW, WHITE, PINK = "#FF6F61", "#FFD23F", "#FFF8E7", "#FF8FB1"
local WOOD, DARK_WOOD, SAND = "#C98B52", "#8A5A34", "#F7DFA0"
local LEAF_COLORS = { "#2FA85A", "#46BF5F", "#1F8F57" }
local HILL_COLORS = { "#3FAE68", "#58BD6A", "#2F9A6B" }
local FAR_COLORS = { "#5FB79A", "#74C2A6" }
local BRIGHT_COLORS = { CORAL, YELLOW, "#2EC9BE", PINK, "#FF9F3F" }
local ROCK = "#8E8577"

-- Le fasce ai lati della strada: dove sta il centro degli oggetti e quanto posto occupano lungo Z si
-- segna qui, così il riempimento non li sovrappone.
local WALK, FRONT, BACK, MIDDLE, WATER = "Walk", "Front", "Back", "Middle", "Water"
local BAND_CENTERS = { [WALK] = 52, [FRONT] = 82, [BACK] = 122, [MIDDLE] = 205, [WATER] = 200 }
-- Il limite di AGENTS.md è 300: qualche pezzo resta libero per i ritocchi.
local PART_BUDGET = 294

local occupied = {}

local function isFree(side, band, z, half)
	if z - half < -LENGTH or z + half > 0 then
		return false
	end
	for _, spot in occupied do
		if spot.side == side and spot.band == band and math.abs(spot.z - z) < spot.half + half then
			return false
		end
	end
	return true
end

local function reserve(side, band, z, half)
	table.insert(occupied, { side = side, band = band, z = z, half = half })
end

-- Un oggetto di Vector. turn: di quanti gradi si gira dalla strada verso chi arriva.
local function addItem(parent, id, side, x, z, options)
	local settings = options or {}
	local model = blocks.addVectorModel(
		parent,
		ZONE_ID .. id,
		CFrame.new(side * x, settings.y or 0, z)
			* CFrame.Angles(0, side * math.rad(90 + (settings.turn or 0)), 0),
		settings.scale
	)
	if model and settings.motion then
		setMotion(model, settings.motion)
	end
	return model
end

-- half: metà del posto occupato lungo Z. turn: gradi verso chi arriva. shift: studs in più dalla strada.
local ITEMS = {
	LampPost = { half = 10 },
	FlowerPlanter = { half = 11 },
	TikiTotem = { half = 10, turn = 25 },
	IceCart = { half = 9 },
	BikeRack = { half = 11 },
	FruitCrates = { half = 11 },
	DancingFriends = { half = 12, turn = 15, motion = "Hop" },
	CheeringCrowd = { half = 13, turn = 15, motion = "Hop" },
	LoungerSet = { half = 13, turn = 10 },
	PicnicSet = { half = 12, turn = 15 },
	SandToys = { half = 12, turn = 20 },
	VolleyCourt = { half = 18, turn = 10 },
	BoardRack = { half = 14, turn = 20 },
	BeachFire = { half = 13 },
	LifeguardTower = { half = 15, turn = 10 },
	RockPool = { half = 15 },
	PalmTall = { half = 10, motion = "Swing" },
	PalmBent = { half = 10, shift = 10, motion = "Swing" },
	PalmTwin = { half = 17, motion = "Swing" },
	PalmBaby = { half = 9, motion = "Swing" },
	JungleBush = { half = 13 },
	SmoothieKiosk = { half = 20, turn = 25 },
	IceCreamKiosk = { half = 20, turn = 25 },
	BoatKiosk = { half = 20, turn = 25 },
	TacoTruck = { half = 21, turn = 25 },
	BeachHouses = { half = 50 },
	HotelRound = { half = 38 },
	HotelTerraces = { half = 48 },
	HillVilla = { half = 56 },
}

-- Mette un oggetto nella sua fascia. Senza z cerca un posto libero; se non c'è restituisce false.
local function place(parent, id, side, band, z)
	local item = ITEMS[id]
	local spot = z
	if not spot then
		for _ = 1, 40 do
			local candidate = random(-LENGTH + item.half, -item.half)
			if isFree(side, band, candidate, item.half) then
				spot = candidate
				break
			end
		end
	end
	if not spot then
		return false
	end
	reserve(side, band, spot, item.half)
	local spread = if band == WALK then 1 elseif band == MIDDLE then 14 else 8
	addItem(
		parent,
		id,
		side,
		BAND_CENTERS[band] + (item.shift or 0) + random(-spread, spread),
		spot,
		{
			y = if band == WALK then 0.7 else 0,
			turn = (item.turn or 0) + random(-6, 6),
			scale = if band == FRONT or band == BACK then random(0.95, 1.2) else 1,
			motion = item.motion,
		}
	)
	return true
end

-- Tavola da surf gigante piantata nella sabbia, con la faccia verso chi arriva.
local function addSurfboard(parent, side, x, z, height, colorHex, tiltDegrees)
	local frame = CFrame.new(side * x, height * 0.44, z)
		* CFrame.Angles(math.rad(-6), math.rad(random(-12, 12)), math.rad(tiltDegrees or 0))
	local width = height * 0.29
	addBlob(parent, "Surfboard", Vector3.new(width, height, 3), frame, colorHex)
	local stripeHex = if colorHex == YELLOW then CORAL else WHITE
	addBlob(parent, "BoardStripe", Vector3.new(width * 0.24, height * 0.93, 3.5), frame, stripeHex)
	for band = -1, 1, 2 do
		addBlob(
			parent,
			"BoardDot",
			Vector3.new(width * 0.5, width * 0.5, 3.8),
			frame * CFrame.new(0, band * height * 0.17, 0),
			if colorHex == "#2EC9BE" then YELLOW else "#2EC9BE"
		)
	end
end

local function addSurfRow(parent, side, z, heights)
	reserve(side, FRONT, z, (#heights * 19 + 8) / 2)
	for index, height in heights do
		addSurfboard(
			parent,
			side,
			FRONT_START + 8 + (index % 2) * 7,
			z - (index - (#heights + 1) / 2) * 19,
			height,
			BRIGHT_COLORS[(index - 1) % #BRIGHT_COLORS + 1],
			random(-7, 7)
		)
	end
end

local function addHill(parent, side, x, z, width, height, colorHex)
	addBlob(
		parent,
		"Hill",
		Vector3.new(width * 1.2, height * 2, width),
		CFrame.new(side * x, -4, z),
		colorHex
	)
end

-- Isola lontana: due cime verdi su una base di sabbia.
local function addIsland(parent, z, height)
	local x = SEA * (FAR_START + random(80, 170))
	addBlob(parent, "IslandSand", Vector3.new(230, 26, 205), CFrame.new(x, 0, z), SAND)
	addBlob(
		parent,
		"IslandPeak",
		Vector3.new(120, height * 2, 125),
		CFrame.new(x - 20, 0, z - 10),
		FAR_COLORS[1]
	)
	addBlob(
		parent,
		"IslandPeak",
		Vector3.new(130, height * 1.2, 120),
		CFrame.new(x + 40, 0, z + 25),
		FAR_COLORS[2]
	)
end

local function addCloud(parent, side, z, y)
	local x = side * random(330, 620)
	for puff = -1, 1 do
		local size = if puff == 0 then 1 else 0.68
		addBlob(
			parent,
			"Cloud",
			Vector3.new(130, 62, 70) * size,
			CFrame.new(x + puff * 62, y - (1 - size) * 25, z),
			"#FFFFFF"
		)
	end
end

-- Il mare: una lastra fino all'orizzonte, la schiuma a riva e tre file di onde che vanno e vengono.
local function addSea(parent)
	local center = SEA * (WATERLINE + SEA_WIDTH / 2)
	addPart(
		parent,
		"Sea",
		Vector3.new(SEA_WIDTH, 1, LENGTH),
		CFrame.new(center, SEA_TOP - 0.5, -LENGTH / 2),
		DEEP
	)
	addPart(
		parent,
		"Shallows",
		Vector3.new(70, 1, LENGTH),
		CFrame.new(SEA * (WATERLINE + 31), SEA_TOP - 0.3, -LENGTH / 2),
		TURQUOISE
	)
	addPart(
		parent,
		"ShoreFoam",
		Vector3.new(5, 1, LENGTH),
		CFrame.new(SEA * (WATERLINE - 4), SEA_TOP - 0.2, -LENGTH / 2),
		FOAM
	)
	for row = 1, 3 do
		for index = 1, 3 do
			local x = SEA * (WATERLINE + 2 + row * 22)
			local z = -LENGTH * (index - 0.5) / 3 + random(-6, 6)
			local size, phase = 0.8 + row * 0.25, row / 3 + index * 0.11
			local crest = addBlob(
				parent,
				"Wave",
				Vector3.new(17 * size, 9 * size, 104),
				CFrame.new(x, 0, z),
				if row == 1 then TURQUOISE else "#1FB0CC"
			)
			local foam = addBlob(
				parent,
				"WaveFoam",
				Vector3.new(7 * size, 4 * size, 98),
				CFrame.new(x - SEA * 4 * size, 3 * size, z),
				FOAM
			)
			-- Stessa fase: la schiuma resta sulla cresta.
			setMotion(crest, "Surge", phase)
			setMotion(foam, "Surge", phase)
		end
	end
end

-- Scoglio su cui le onde si rompono: gli spruzzi stanno sott'acqua finché non saltano.
local function addSplashRock(parent, z)
	local x = SEA * (WATERLINE + 34)
	addBlob(parent, "Rock", Vector3.new(26, 24, 30), CFrame.new(x, 1, z), ROCK)
	addBlob(parent, "Rock", Vector3.new(18, 15, 17), CFrame.new(x + 13, 0, z + 14), "#A39A8A")
	for cluster = 0, 1 do
		local pivot = CFrame.new(x + 17, -7, z - 6 + cluster * 22)
		local splash = addMovingGroup(parent, "Splash", "Splash", pivot, cluster * 0.45)
		for drop = 1, 6 do
			local size = random(2.6, 5)
			addBlob(
				splash,
				"Drop",
				Vector3.new(size, size * 1.3, size),
				pivot * CFrame.new(random(-7, 7), random(-4, 3), random(-7, 7)),
				if drop % 3 == 0 then TURQUOISE else FOAM
			)
		end
	end
end

local function addSailboat(parent, x, z, colorHex)
	local pivot = CFrame.new(SEA * x, 0, z) * CFrame.Angles(0, math.rad(random(35, 65)), 0)
	local boat = addMovingGroup(parent, "Sailboat", "Bob", pivot)
	addBlob(boat, "Hull", Vector3.new(16, 16, 46), pivot * CFrame.new(0, 3, 0), WHITE)
	addPart(boat, "Deck", Vector3.new(11, 2, 32), pivot * CFrame.new(0, 11, 0), WOOD)
	addPole(boat, "Mast", 2, 66, pivot * CFrame.new(0, 40, 0), DARK_WOOD)
	addPart(
		boat,
		"Sail",
		Vector3.new(1.2, 50, 25),
		pivot * CFrame.new(0, 43, 14) * CFrame.Angles(0, math.pi, 0),
		colorHex,
		false,
		"WedgePart"
	)
	addPart(
		boat,
		"Sail",
		Vector3.new(1.2, 38, 17),
		pivot * CFrame.new(0, 36, -10),
		WHITE,
		false,
		"WedgePart"
	)
end

-- Papera gonfiabile gigante che galleggia.
local function addRubberDuck(parent, z)
	local pivot = CFrame.new(SEA * 185, 0, z) * CFrame.Angles(0, math.rad(-140), 0)
	local duck = addMovingGroup(parent, "RubberDuck", "Bob", pivot)
	addBlob(duck, "DuckBody", Vector3.new(50, 38, 66), pivot * CFrame.new(0, 12, 0), YELLOW)
	addBlob(
		duck,
		"DuckTail",
		Vector3.new(20, 14, 26),
		pivot * CFrame.new(0, 26, 29) * CFrame.Angles(math.rad(-35), 0, 0),
		YELLOW
	)
	addBlob(duck, "DuckHead", Vector3.new(34, 34, 34), pivot * CFrame.new(0, 45, -17), YELLOW)
	addBlob(duck, "DuckBeak", Vector3.new(18, 7, 18), pivot * CFrame.new(0, 42, -36), "#FF8A2B")
	for eye = -1, 1, 2 do
		addBlob(
			duck,
			"DuckEye",
			Vector3.new(5, 7, 5),
			pivot * CFrame.new(eye * 10, 51, -30),
			"#22303A"
		)
		addBlob(
			duck,
			"DuckWing",
			Vector3.new(8, 20, 34),
			pivot * CFrame.new(eye * 25, 16, 5),
			"#FFC21F"
		)
	end
end

-- Faro a strisce su uno scoglio, con la luce che gira.
local function addLighthouse(parent, z)
	local x = SEA * (MIDDLE_START + 45)
	addBlob(parent, "Rock", Vector3.new(80, 34, 76), CFrame.new(x, 0, z), ROCK)
	for ring = 0, 5 do
		addPole(
			parent,
			"LighthouseRing",
			36 - ring * 3,
			21,
			CFrame.new(x, 20 + ring * 20, z),
			if ring % 2 == 0 then CORAL else WHITE
		)
	end
	addPole(parent, "LighthouseDeck", 32, 3, CFrame.new(x, 132, z), "#22405A")
	addPole(parent, "LighthouseLamp", 15, 13, CFrame.new(x, 140, z), YELLOW, true)
	addBlob(parent, "LighthouseRoof", Vector3.new(25, 20, 25), CFrame.new(x, 148, z), CORAL)
	local pivot = CFrame.new(x, 140, z)
	local beams = addMovingGroup(parent, "LighthouseBeams", "Spin", pivot)
	for half = -1, 1, 2 do
		local beam = addPart(
			beams,
			"Beam",
			Vector3.new(60, 5, 5),
			pivot * CFrame.new(half * 36, 0, 0),
			"#FFF6C2",
			true
		)
		beam.Transparency = 0.6
	end
end

-- Gabbiani che volano in cerchio.
local function addGulls(parent, side, x, z, y, count)
	local pivot = CFrame.new(side * x, y, z)
	local flock = addMovingGroup(parent, "Gulls", "Soar", pivot)
	for index = 1, count do
		local frame = pivot
			* CFrame.Angles(0, index * 2 * math.pi / count + random(-0.3, 0.3), 0)
			* CFrame.new(random(17, 26), random(-6, 6), 0)
		addBlob(flock, "GullBody", Vector3.new(3, 3, 9), frame, "#FFFFFF")
		for wing = -1, 1, 2 do
			addPart(
				flock,
				"GullWing",
				Vector3.new(10, 0.7, 3.4),
				frame * CFrame.Angles(0, 0, wing * math.rad(22)) * CFrame.new(wing * 5.4, 0.4, 0),
				if wing > 0 then "#E6EEF2" else "#F7FBFD"
			)
		end
		addBlob(
			flock,
			"GullBeak",
			Vector3.new(1.2, 1.2, 3),
			frame * CFrame.new(0, 0, -5),
			"#FF9F3F"
		)
	end
end

-- Pallone da spiaggia gigante che rimbalza piano.
local function addBeachBall(parent, side, x, z, size)
	local pivot = CFrame.new(side * x, size / 2, z)
		* CFrame.Angles(math.rad(20), math.rad(25), math.rad(18))
	local ball = addMovingGroup(parent, "BeachBall", "Bob", pivot)
	addBlob(ball, "BallBody", Vector3.new(size, size, size), pivot, WHITE)
	for stripe, colorHex in { CORAL, YELLOW, "#2EC9BE" } do
		addBlob(
			ball,
			"BallStripe",
			Vector3.new(size * 0.3, size * 1.02, size * 1.02),
			pivot * CFrame.Angles(0, stripe * math.pi / 3, 0),
			colorHex
		)
	end
end

local function addPromenade(parent)
	local width = FRONT_START + 3 - SIDEWALK_START
	local center = SIDEWALK_START + width / 2
	for side = -1, 1, 2 do
		addPart(
			parent,
			"Promenade",
			Vector3.new(width, 1.2, LENGTH),
			CFrame.new(side * center, 0.1, -LENGTH / 2),
			if side == SHORE then "#D9A066" else SAND
		)
		addPart(
			parent,
			"Curb",
			Vector3.new(1.2, 1.8, LENGTH),
			CFrame.new(side * SIDEWALK_START, 0.5, -LENGTH / 2),
			if side == SHORE then CORAL else WHITE
		)
	end
	-- Le assi della passeggiata fanno sentire la velocità.
	for plank = 1, 6 do
		addPart(
			parent,
			"Plank",
			Vector3.new(width - 2, 0.3, 4),
			CFrame.new(SHORE * center, 0.75, -LENGTH * (plank - 0.5) / 6),
			WOOD
		)
	end
end

-- Lo sfondo di un modulo: isola e nuvole sul mare, edifici e colline a terra.
local function addBackground(parent, buildings)
	addIsland(parent, -LENGTH * random(0.4, 0.6), random(210, 290))
	addCloud(parent, SEA, -LENGTH * random(0.3, 0.7), random(330, 460))
	addCloud(parent, SHORE, -LENGTH * random(0.3, 0.7), random(400, 520))
	local slot = LENGTH / #buildings
	for index, id in buildings do
		place(parent, id, SHORE, MIDDLE, -slot * (index - 0.5))
	end
	for index = 1, 3 do
		local z = -LENGTH * index / 4
		addHill(parent, SHORE, FAR_START + 110, z, 185, random(170, 290), pick(FAR_COLORS))
	end
end

-- Che cosa riempie ogni fascia, dal più frequente. Ogni modulo parte da un punto diverso dell'elenco.
local FILLERS = {
	{
		side = SHORE,
		band = WALK,
		ids = {
			"LampPost",
			"CheeringCrowd",
			"FlowerPlanter",
			"FruitCrates",
			"LampPost",
			"DancingFriends",
			"BikeRack",
			"TikiTotem",
			"IceCart",
		},
	},
	{
		side = SEA,
		band = FRONT,
		ids = {
			"LoungerSet",
			"PalmBent",
			"SandToys",
			"PicnicSet",
			"PalmTwin",
			"VolleyCourt",
			"RockPool",
			"LoungerSet",
			"BoardRack",
			"PalmTall",
			"BeachFire",
		},
	},
	{
		side = SHORE,
		band = FRONT,
		ids = { "PalmTall", "JungleBush", "PalmBent", "PalmBaby", "PalmTwin", "JungleBush" },
	},
	{
		side = SEA,
		band = WALK,
		ids = {
			"LampPost",
			"CheeringCrowd",
			"FlowerPlanter",
			"TikiTotem",
			"LampPost",
			"DancingFriends",
			"BikeRack",
		},
	},
	{
		side = SHORE,
		band = BACK,
		ids = { "BeachHouses", "PalmTwin", "JungleBush", "PalmTall", "JungleBush", "PalmBaby" },
	},
}

local function countParts(model)
	local count = 0
	for _, instance in model:GetDescendants() do
		if instance:IsA("BasePart") then
			count += 1
		end
	end
	return count
end

-- Riempie a turno le fasce finché c'è posto o si arriva al limite di pezzi.
local function fill(model, start)
	local nextIndexes = {}
	for index = 1, #FILLERS do
		nextIndexes[index] = start
	end
	local misses = 0
	while misses < 40 do
		for index, filler in FILLERS do
			-- Nessun oggetto da riempimento supera gli 8 pezzi.
			if countParts(model) > PART_BUDGET - 8 then
				return
			end
			local id = filler.ids[nextIndexes[index] % #filler.ids + 1]
			nextIndexes[index] += 1
			if not place(model, id, filler.side, filler.band) then
				misses += 1
			end
		end
	end
end

-- I modelli di Vector grandi, verso la strada: il centro è a FRONT_START + metà profondità.
local function addShoreModel(parent, modelId, side, z, halfDepth)
	reserve(side, FRONT, z, 39)
	blocks.addVectorModel(
		parent,
		modelId,
		CFrame.new(side * (FRONT_START + halfDepth), 0, z) * CFrame.Angles(0, side * math.pi / 2, 0)
	)
end

-- I giganti in mare. half: metà del posto occupato lungo Z.
local function addSeaGiant(parent, id, z, half, motion)
	reserve(SEA, WATER, z, half)
	addItem(parent, id, SEA, BAND_CENTERS[WATER], z, { turn = 25, motion = motion })
end

-- Per ogni modulo solo ciò che ha di diverso dagli altri: il resto lo mette fill.
local MODULES = {
	-- L'arrivo dal portale: tavole giganti ai due lati e folla.
	TropicalBeach01 = function(model)
		addSurfRow(model, SEA, -75, { 40, 52, 44 })
		addSurfRow(model, SHORE, -75, { 46, 38, 54 })
		place(model, "CheeringCrowd", SEA, WALK, -50)
		place(model, "CheeringCrowd", SHORE, WALK, -50)
		place(model, "DancingFriends", SHORE, WALK, -80)
		place(model, "SmoothieKiosk", SHORE, FRONT, -190)
		place(model, "LifeguardTower", SEA, FRONT, -200)
		addSailboat(model, 190, -110, CORAL)
		addBackground(model, { "HillVilla", "HotelRound" })
	end,
	TropicalBeach02 = function(model)
		addShoreModel(model, "TropicalBeachCoconutBar", SHORE, -150, 28)
		place(model, "TacoTruck", SHORE, FRONT, -245)
		place(model, "VolleyCourt", SEA, FRONT, -110)
		addSplashRock(model, -60)
		addSeaGiant(model, "PirateShip", -190, 70, "Bob")
		addBackground(model, { "HotelTerraces", "HillVilla" })
	end,
	TropicalBeach03 = function(model)
		place(model, "LifeguardTower", SEA, FRONT, -120)
		place(model, "IceCreamKiosk", SHORE, FRONT, -70)
		place(model, "TacoTruck", SHORE, FRONT, -165)
		place(model, "SmoothieKiosk", SHORE, FRONT, -250)
		addSeaGiant(model, "Flamingo", -90, 35, "Bob")
		addGulls(model, SEA, 80, -180, 72, 3)
		addBackground(model, { "HotelRound", "HotelRound", "HotelTerraces" })
	end,
	-- L'onda gigante che si arriccia sopra la strada: una volta sola.
	TropicalBeach04 = function(model)
		blocks.addVectorModel(model, "TropicalBeachWave", CFrame.new(0, 0, -150))
		-- L'onda esce dal mare: qui la riva resta libera.
		reserve(SEA, WALK, -150, 62)
		reserve(SEA, FRONT, -150, 62)
		place(model, "CheeringCrowd", SHORE, WALK, -60)
		place(model, "CheeringCrowd", SHORE, WALK, -90)
		place(model, "BoatKiosk", SHORE, FRONT, -255)
		addGulls(model, SEA, 82, -50, 80, 4)
		addBackground(model, { "HotelTerraces", "HotelRound" })
	end,
	TropicalBeach05 = function(model)
		addShoreModel(model, "TropicalBeachSurfShop", SHORE, -120, 28)
		addSurfRow(model, SEA, -190, { 48, 38, 56, 42 })
		place(model, "IceCreamKiosk", SHORE, FRONT, -220)
		place(model, "BoardRack", SHORE, WALK, -75)
		addRubberDuck(model, -110)
		addBackground(model, { "HillVilla", "HotelTerraces" })
	end,
	TropicalBeach06 = function(model)
		addLighthouse(model, -170)
		addSplashRock(model, -230)
		addSurfRow(model, SHORE, -60, { 50, 40, 46 })
		place(model, "BoatKiosk", SHORE, FRONT, -165)
		place(model, "RockPool", SEA, FRONT, -240)
		addGulls(model, SHORE, 86, -230, 74, 3)
		addBackground(model, { "HotelRound", "HillVilla" })
	end,
	TropicalBeach07 = function(model)
		-- Il castello sta tra la strada e l'acqua: 40 studs di profondità in tutto.
		addShoreModel(model, "TropicalBeachCastle", SEA, -150, 20)
		place(model, "SandToys", SEA, FRONT, -95)
		place(model, "IceCreamKiosk", SHORE, FRONT, -60)
		place(model, "TacoTruck", SHORE, FRONT, -160)
		addBeachBall(model, SHORE, 78, -245, 24)
		reserve(SHORE, FRONT, -245, 15)
		addSeaGiant(model, "StiltHuts", -150, 70)
		addBackground(model, { "HotelTerraces", "HotelRound" })
	end,
	TropicalBeach08 = function(model)
		addBeachBall(model, SEA, 82, -90, 30)
		reserve(SEA, FRONT, -90, 18)
		addSurfRow(model, SHORE, -205, { 38, 54, 44, 50 })
		place(model, "BoatKiosk", SHORE, FRONT, -90)
		place(model, "BeachFire", SEA, FRONT, -200)
		addSeaGiant(model, "Whale", -150, 60)
		addBackground(model, { "HotelRound", "HillVilla" })
	end,
}

local names = {}
for name in MODULES do
	table.insert(names, name)
end
table.sort(names)
for index, name in names do
	blocks.setSeed(6151 * index)
	table.clear(occupied)
	local model = blocks.createModel(name, LENGTH)
	addPromenade(model)
	addSea(model)
	MODULES[name](model)
	fill(model, index)
	blocks.save(model, `{FOLDER}/ZoneModules/{name}.rbxm`)
end

-- La zona intera, semplificata, per le viste dall'alto: spiaggia, mare, isole, palme enormi e l'onda
-- ingrandita al suo posto. Parte dall'origine e si estende verso -Z come i moduli.
local ZONE_LENGTH = LENGTH * MODULE_COUNT
local STRIP_COUNT = 4
-- Il posto dell'onda in ZoneConfig: metà del decimo modulo.
local WAVE_Z = -9.5 * LENGTH
blocks.setSeed(2718)
local strip = blocks.createModel(ZONE_ID, ZONE_LENGTH)
for index = 1, STRIP_COUNT do
	-- Un blocco solo sarebbe più lungo di quanto permette Roblox (2048 studs).
	local length = ZONE_LENGTH / STRIP_COUNT
	local z = -(index - 0.5) * length
	addPart(strip, "Ground", Vector3.new(700, 1, length), CFrame.new(150, -1, z), SAND)
	addPart(strip, "Sea", Vector3.new(300, 1, length), CFrame.new(-350, -0.8, z), TURQUOISE)
	addPart(strip, "Foam", Vector3.new(30, 1, length), CFrame.new(-205, -0.6, z), FOAM)
	addPart(strip, "Road", Vector3.new(120, 1, length), CFrame.new(0, 0, z), CORAL, true)
end
for index = 1, 10 do
	local z = -(index - 0.5) * ZONE_LENGTH / 10
	addBlob(
		strip,
		"Hill",
		Vector3.new(230, random(300, 620), 330),
		CFrame.new(random(330, 390), 0, z),
		pick(HILL_COLORS)
	)
	if index % 2 == 0 then
		addBlob(
			strip,
			"Island",
			Vector3.new(130, random(200, 360), 190),
			CFrame.new(-410, 0, z),
			pick(HILL_COLORS)
		)
	end
	local top = CFrame.new(150, 190, z + 150)
	addPole(strip, "Trunk", 24, 190, CFrame.new(150, 95, z + 150), WOOD)
	for leaf = 1, 3 do
		addBlob(
			strip,
			"Leaf",
			Vector3.new(230, 24, 60),
			top * CFrame.Angles(0, leaf * math.pi / 3, 0),
			pick(LEAF_COLORS)
		)
	end
end
blocks.addVectorModel(strip, "TropicalBeachWave", CFrame.new(0, 0, WAVE_Z), 3)
blocks.save(strip, `{FOLDER}/MapLOD/{ZONE_ID}.rbxm`)

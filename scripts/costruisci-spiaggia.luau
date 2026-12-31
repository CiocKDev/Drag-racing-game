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
local addMovingGroup, addSign, setMotion = blocks.addMovingGroup, blocks.addSign, blocks.setMotion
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
local WOOD, DARK_WOOD, THATCH, SAND = "#C98B52", "#8A5A34", "#E3B657", "#F7DFA0"
local LEAF_COLORS = { "#2FA85A", "#46BF5F", "#1F8F57" }
local HILL_COLORS = { "#3FAE68", "#58BD6A", "#2F9A6B" }
local FAR_COLORS = { "#5FB79A", "#74C2A6" }
local HOTEL_COLORS = { "#FFB8A1", "#FFE3A3", "#A9E5DC", "#FFC9D9" }
local BRIGHT_COLORS = { CORAL, YELLOW, "#2EC9BE", PINK, "#FF9F3F" }
local ROCK = "#8E8577"
local SKIN_COLORS = { "#F2C29B", "#8D5A3B", "#D99A6C" }

-- Palma piegata che dondola. lean è di quanti gradi si piega in tutto, verso la strada se è positivo.
local function addPalm(parent, side, x, z, height, lean)
	local base = CFrame.new(side * x, -1, z)
	local palm = addMovingGroup(parent, "Palm", "Swing", base)
	local segmentCount = 5
	local segmentHeight = height / segmentCount
	local frame = base * CFrame.Angles(0, math.rad(random(-25, 25)), 0)
	for segment = 1, segmentCount do
		frame *= CFrame.Angles(0, 0, side * math.rad(lean / segmentCount))
		addPole(
			palm,
			"Trunk",
			height * (0.095 - segment * 0.008),
			segmentHeight + 1.5,
			frame * CFrame.new(0, segmentHeight / 2, 0),
			if segment % 2 == 1 then WOOD else "#B57A45"
		)
		frame *= CFrame.new(0, segmentHeight, 0)
	end
	-- La chioma resta orizzontale anche se il tronco è piegato.
	local crown = CFrame.new(frame.Position)
	local leafLength = height * 0.3 + 4
	for leaf = 1, 7 do
		local turned = crown * CFrame.Angles(0, (leaf + random(-0.2, 0.2)) * 2 * math.pi / 7, 0)
		local colorHex = pick(LEAF_COLORS)
		local inner = turned * CFrame.Angles(0, 0, math.rad(14))
		addBlob(
			palm,
			"Leaf",
			Vector3.new(leafLength * 0.75, 1.4, leafLength * 0.32),
			inner * CFrame.new(leafLength * 0.33, 0, 0),
			colorHex
		)
		addBlob(
			palm,
			"LeafTip",
			Vector3.new(leafLength * 0.7, 1.2, leafLength * 0.26),
			inner
				* CFrame.new(leafLength * 0.58, 0, 0)
				* CFrame.Angles(0, 0, math.rad(-48))
				* CFrame.new(leafLength * 0.27, 0, 0),
			colorHex
		)
	end
	for nut = -1, 1, 2 do
		local size = height * 0.06
		addBlob(
			palm,
			"Coconut",
			Vector3.new(size, size, size),
			crown * CFrame.new(nut * size * 0.7, -size * 0.7, size * 0.5),
			DARK_WOOD
		)
	end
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

local function addUmbrella(parent, side, x, z, scale)
	local colorHex = pick(BRIGHT_COLORS)
	local frame = CFrame.new(side * x, 0, z) * CFrame.Angles(0, 0, math.rad(random(-9, 9)))
	addPole(parent, "UmbrellaPole", 0.9 * scale, 15 * scale, frame * CFrame.new(0, 7, 0), WHITE)
	local top = frame * CFrame.new(0, 13.5 * scale, 0)
	addBlob(parent, "Umbrella", Vector3.new(19, 7, 19) * scale, top, colorHex)
	addBlob(parent, "UmbrellaStripe", Vector3.new(6.5, 7.4, 19.2) * scale, top, WHITE)
	addBlob(parent, "UmbrellaStripe", Vector3.new(19.2, 7.4, 6.5) * scale, top, WHITE)
	addPart(
		parent,
		"Towel",
		Vector3.new(6, 0.5, 12) * scale,
		CFrame.new(side * (x + 9 * scale), 0, z) * CFrame.Angles(0, math.rad(random(-30, 30)), 0),
		pick(BRIGHT_COLORS)
	)
end

-- Bagnanti che saltano insieme. center è a terra, al centro del gruppo.
local function addCrowd(parent, center, count, spacing)
	local pivot = CFrame.new(center)
	local group = addMovingGroup(parent, "Crowd", "Hop", pivot)
	for index = 1, count do
		local z = (index - (count + 1) / 2) * spacing
		local x, height = random(-1.5, 1.5), random(4, 5.4)
		local bodySize = Vector3.new(2.6, height, 3)
		local body = pivot * CFrame.new(x, height / 2, z)
		addPart(group, "CrowdBody", bodySize, body, pick(BRIGHT_COLORS))
		addBlob(
			group,
			"CrowdHead",
			Vector3.new(3, 3, 3),
			pivot * CFrame.new(x, height + 1.3, z),
			pick(SKIN_COLORS)
		)
		if index % 2 == 0 then
			addBlob(
				group,
				"StrawHat",
				Vector3.new(5.4, 1.4, 5.4),
				pivot * CFrame.new(x, height + 2.5, z),
				THATCH
			)
		end
	end
end

-- Chiosco con tetto di paglia, tenda a strisce e un frutto gigante che gira.
local function addKiosk(parent, z, textId, colorHex, fruitHex)
	local x = FRONT_START + 17
	local center = CFrame.new(SHORE * x, 0, z)
	addPart(parent, "KioskFloor", Vector3.new(34, 2, 38), center * CFrame.new(0, 0.5, 0), WOOD)
	addPart(parent, "KioskWall", Vector3.new(20, 20, 32), center * CFrame.new(5, 11, 0), colorHex)
	addPart(parent, "Counter", Vector3.new(7, 9, 34), center * CFrame.new(-11, 5, 0), WHITE)
	addPart(parent, "CounterTop", Vector3.new(9, 1.4, 36), center * CFrame.new(-11, 10, 0), WOOD)
	addPart(parent, "KioskInside", Vector3.new(1, 11, 26), center * CFrame.new(-5.2, 15, 0), "#7A3F3A")
	for corner = -1, 1, 2 do
		addPole(parent, "KioskPost", 2, 22, center * CFrame.new(-14, 11, corner * 17), DARK_WOOD)
	end
	for stripe = 0, 5 do
		addPart(
			parent,
			"Awning",
			Vector3.new(13, 1.2, 6.4),
			center
				* CFrame.new(-12, 21, (stripe - 2.5) * 6.4)
				* CFrame.Angles(0, 0, math.rad(20)),
			if stripe % 2 == 0 then colorHex else WHITE
		)
	end
	for layer = 0, 2 do
		addPart(
			parent,
			"ThatchRoof",
			Vector3.new(36 - layer * 10, 5, 42 - layer * 10),
			center * CFrame.new(1, 25 + layer * 4.6, 0),
			if layer == 1 then "#CF9F45" else THATCH
		)
	end
	local pivot = center * CFrame.new(1, 44, 0)
	local fruit = addMovingGroup(parent, "Fruit", "Spin", pivot)
	addBlob(fruit, "FruitBody", Vector3.new(15, 14, 15), pivot, fruitHex)
	addBlob(
		fruit,
		"FruitLeaf",
		Vector3.new(11, 1.6, 5),
		pivot * CFrame.new(4, 8, 0) * CFrame.Angles(0, 0, math.rad(25)),
		LEAF_COLORS[2]
	)
	addBlob(
		fruit,
		"FruitStraw",
		Vector3.new(1.8, 15, 1.8),
		pivot * CFrame.new(-4, 9, 0) * CFrame.Angles(0, 0, math.rad(18)),
		WHITE
	)
	-- Di faccia a chi arriva, sul fianco del chiosco.
	addSign(parent, textId, (center * CFrame.new(1, 14, 20.5)).Position, 26, 9, WHITE, "#D94F45")
end

-- Capanna del bagnino su palafitte, dal lato del mare.
local function addLifeguardHut(parent, z)
	local center = CFrame.new(SEA * (FRONT_START + 16), 0, z)
	for _, x in { -8, 8 } do
		for _, offsetZ in { -8, 8 } do
			addPart(
				parent,
				"HutLeg",
				Vector3.new(1.8, 22, 1.8),
				center * CFrame.new(x, 10, offsetZ) * CFrame.Angles(0, 0, math.rad(x * 0.7)),
				WHITE
			)
		end
	end
	addPart(parent, "HutFloor", Vector3.new(27, 1.6, 27), center * CFrame.new(0, 21, 0), WOOD)
	addPart(parent, "HutBody", Vector3.new(19, 15, 19), center * CFrame.new(0, 29, 0), CORAL)
	addPart(parent, "HutBand", Vector3.new(19.6, 3, 19.6), center * CFrame.new(0, 25, 0), WHITE)
	addPart(parent, "HutWindow", Vector3.new(1, 6, 11), center * CFrame.new(9.4, 31, 0), "#2F6E8E")
	for half = -1, 1, 2 do
		addPart(
			parent,
			"HutRoof",
			Vector3.new(26, 9, 14),
			center * CFrame.new(0, 41, half * 7) * CFrame.Angles(0, if half > 0 then math.pi else 0, 0),
			YELLOW,
			false,
			"WedgePart"
		)
	end
	addPart(
		parent,
		"HutRamp",
		Vector3.new(7, 1.2, 34),
		center * CFrame.new(0, 10, 26) * CFrame.Angles(math.rad(38), 0, 0),
		WOOD
	)
	local pivot = center * CFrame.new(-8, 45, 0)
	addPole(parent, "FlagPole", 1, 20, pivot * CFrame.new(0, 8, 0), WHITE)
	local flag = addPart(
		parent,
		"Flag",
		Vector3.new(13, 7, 0.6),
		pivot * CFrame.new(7, 14, 0),
		CORAL
	)
	setMotion(flag, "Swing")
end

-- Albergo color pastello con i balconi, sullo sfondo.
local function addHotel(parent, z, width, height)
	local depth = random(48, 64)
	local frame = CFrame.new(SHORE * (MIDDLE_START + random(4, 30) + depth / 2), 0, z)
		* CFrame.Angles(0, math.rad(random(-9, 9)), math.rad(random(-3, 3)))
	local colorHex = pick(HOTEL_COLORS)
	addPart(
		parent,
		"Hotel",
		Vector3.new(depth, height, width),
		frame * CFrame.new(0, height / 2 - 3, 0),
		colorHex
	)
	local floorCount = 6
	for floor = 1, floorCount do
		local y = height * (floor - 0.3) / floorCount
		addPart(
			parent,
			"Balcony",
			Vector3.new(depth + 7, 3.4, width + 7),
			frame * CFrame.new(0, y, 0),
			WHITE
		)
		addPart(
			parent,
			"HotelWindows",
			Vector3.new(depth + 1, height / floorCount * 0.4, width * 0.8),
			frame * CFrame.new(0, y + height / floorCount * 0.35, 0),
			"#4FA9C9"
		)
	end
	addBlob(
		parent,
		"HotelDome",
		Vector3.new(depth * 0.9, 34, width * 0.9),
		frame * CFrame.new(0, height - 2, 0),
		pick({ CORAL, "#2EC9BE", YELLOW })
	)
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
				frame
					* CFrame.Angles(0, 0, wing * math.rad(22))
					* CFrame.new(wing * 5.4, 0.4, 0),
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
	for index = 1, 2 do
		local x, z = SHORE * (SIDEWALK_START + 7), -LENGTH * (index - 0.6) / 2
		addPole(parent, "LampPole", 1.4, 24, CFrame.new(x, 12, z), WHITE)
		addBlob(parent, "LampBulb", Vector3.new(6, 6, 6), CFrame.new(x, 25, z), YELLOW, true)
	end
end

-- Lo sfondo di un modulo: isole e nuvole sul mare, alberghi e colline a terra.
local function addBackground(parent, hotelHeights)
	addIsland(parent, -LENGTH * random(0.4, 0.6), random(210, 290))
	addCloud(parent, SEA, -LENGTH * random(0.3, 0.7), random(330, 460))
	addCloud(parent, SHORE, -LENGTH * random(0.3, 0.7), random(400, 520))
	local slot = LENGTH / #hotelHeights
	for index, height in hotelHeights do
		local z = -slot * (index - 0.5)
		if height > 0 then
			addHotel(parent, z, slot * random(0.42, 0.5), height)
		else
			local size = math.min(slot * 1.15, 180)
			addHill(parent, SHORE, MIDDLE_START + size * 0.75, z, size, 125, pick(HILL_COLORS))
		end
	end
	for index = 1, 2 do
		local z = -LENGTH * (index - 0.5) / 2
		addHill(parent, SHORE, FAR_START + 150, z, 185, random(220, 320), pick(FAR_COLORS))
	end
end

-- Palme in fila lungo la riva o dietro i chioschi. zs sono i posti; le altezze variano da sole.
local function addPalms(parent, side, x, zs)
	for index, z in zs do
		local height = random(38, 62)
		addPalm(parent, side, x + (index % 2) * 9, z, height, random(22, 44))
	end
end

-- Per ogni modulo: ciò che ha di diverso dagli altri. I modelli di Vector verso la strada hanno il
-- centro a FRONT_START + metà profondità.
local function addShoreModel(parent, modelId, side, z, halfDepth)
	blocks.addVectorModel(
		parent,
		modelId,
		CFrame.new(side * (FRONT_START + halfDepth), 0, z) * CFrame.Angles(0, side * math.pi / 2, 0)
	)
end

local MODULES = {
	-- L'arrivo dal portale: tavole giganti ai due lati e folla.
	TropicalBeach01 = function(model)
		addSurfRow(model, SEA, -75, { 40, 52, 44 })
		addSurfRow(model, SHORE, -75, { 46, 38, 54 })
		addCrowd(model, Vector3.new(SEA * 52, 0.7, -80), 6, 5)
		addCrowd(model, Vector3.new(SHORE * 54, 0.7, -80), 6, 5)
		addPalms(model, SHORE, 74, { -140, -240, -285 })
		addPalms(model, SEA, 74, { -150, -270 })
		addKiosk(model, -190, "Smoothies", "#2EC9BE", CORAL)
		addSailboat(model, 190, -110, CORAL)
		addGulls(model, SEA, 84, -200, 66, 4)
		addBackground(model, { 0, 150 })
	end,
	TropicalBeach02 = function(model)
		addShoreModel(model, "TropicalBeachCoconutBar", SHORE, -150, 28)
		addPalms(model, SHORE, 74, { -30, -75, -230, -280 })
		addPalms(model, SEA, 76, { -40, -170 })
		for index = 1, 4 do
			addUmbrella(model, SEA, 68 + (index % 2) * 16, -60 - index * 42, 1.2)
		end
		addCrowd(model, Vector3.new(SEA * 56, 0.7, -110), 5, 5)
		addSailboat(model, 210, -210, YELLOW)
		addSplashRock(model, -80)
		addBackground(model, { 170, 0 })
	end,
	TropicalBeach03 = function(model)
		addLifeguardHut(model, -120)
		addPalms(model, SEA, 78, { -35, -215, -275 })
		addKiosk(model, -80, "IceCream", PINK, "#FFF1D6")
		addKiosk(model, -215, "Smoothies", YELLOW, "#FF9F3F")
		addPalms(model, SHORE, 78, { -25, -145, -275 })
		addGulls(model, SEA, 80, -180, 72, 3)
		addSailboat(model, 185, -240, "#FF9F3F")
		addBackground(model, { 0, 0 })
	end,
	-- L'onda gigante che si arriccia sopra la strada: una volta sola.
	TropicalBeach04 = function(model)
		blocks.addVectorModel(model, "TropicalBeachWave", CFrame.new(0, 0, -150))
		addPalms(model, SHORE, 74, { -30, -70, -240, -280 })
		addPalms(model, SEA, 78, { -35, -265 })
		addSurfRow(model, SHORE, -262, { 36 })
		addCrowd(model, Vector3.new(SHORE * 54, 0.7, -50), 6, 5)
		addGulls(model, SEA, 82, -50, 80, 4)
		addBackground(model, { 160, 0, 140 })
	end,
	TropicalBeach05 = function(model)
		addShoreModel(model, "TropicalBeachSurfShop", SHORE, -120, 28)
		addPalms(model, SHORE, 76, { -30, -200, -240, -285 })
		addSurfRow(model, SEA, -190, { 48, 38, 56, 42 })
		addPalms(model, SEA, 74, { -40, -90, -280 })
		addCrowd(model, Vector3.new(SEA * 53, 0.7, -190), 6, 5)
		addRubberDuck(model, -110)
		addBackground(model, { 0, 180 })
	end,
	TropicalBeach06 = function(model)
		addLighthouse(model, -170)
		addSplashRock(model, -230)
		addPalms(model, SEA, 74, { -30, -120, -200 })
		for index = 1, 3 do
			addUmbrella(model, SEA, 70 + (index % 2) * 14, -30 - index * 62, 1.3)
		end
		addSurfRow(model, SHORE, -60, { 50, 40, 46 })
		addKiosk(model, -165, "Boats", CORAL, YELLOW)
		addPalms(model, SHORE, 76, { -110, -230, -280 })
		addGulls(model, SHORE, 86, -230, 74, 3)
		addBackground(model, { 150, 0 })
	end,
	TropicalBeach07 = function(model)
		-- Il castello sta tra la strada e l'acqua: 40 studs di profondità in tutto.
		addShoreModel(model, "TropicalBeachCastle", SEA, -150, 20)
		addPalms(model, SEA, 74, { -35, -265 })
		addKiosk(model, -60, "IceCream", "#2EC9BE", PINK)
		addPalms(model, SHORE, 74, { -115, -160, -205, -285 })
		addBeachBall(model, SHORE, 74, -245, 24)
		addCrowd(model, Vector3.new(SEA * 53, 0.7, -80), 6, 5)
		addSailboat(model, 205, -70, PINK)
		addBackground(model, { 0, 165 })
	end,
	TropicalBeach08 = function(model)
		addBeachBall(model, SEA, 78, -90, 30)
		addPalms(model, SEA, 74, { -30, -160, -230 })
		addSurfRow(model, SEA, -275, { 44 })
		addPalms(model, SHORE, 74, { -30, -80, -130 })
		addSurfRow(model, SHORE, -205, { 38, 54, 44, 50 })
		addCrowd(model, Vector3.new(SHORE * 54, 0.7, -120), 6, 5)
		addSailboat(model, 180, -60, "#2EC9BE")
		addSailboat(model, 230, -210, CORAL)
		addGulls(model, SEA, 84, -200, 68, 4)
		addBackground(model, { 0, 0 })
	end,
}

local names = {}
for name in MODULES do
	table.insert(names, name)
end
table.sort(names)
for index, name in names do
	blocks.setSeed(6151 * index)
	local model = blocks.createModel(name, LENGTH)
	addPromenade(model)
	addSea(model)
	MODULES[name](model)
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

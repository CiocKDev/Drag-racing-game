-- Costruisce con blocchi semplici i moduli del Vuoto Arcobaleno, sempre uguali a ogni lancio:
--   lune run scripts/costruisci-arcobaleno
-- Scrive src/ReplicatedStorage/Assets/ZoneModules/RainbowVoid<NN>.rbxm e la versione semplificata
-- Assets/MapLOD/RainbowVoid.rbxm. Solo forme geometriche sospese nel bianco: da 01 a 08 si ripetono, da 09
-- a 12 tutto si scompone mentre la strada si dissolve, 13 è il monumento. I modelli di Vector arrivano da
-- prepara-zona: finché mancano il loro posto resta vuoto. Misure: AGENTS.md.

local roblox = require("@lune/roblox")

local blocks = require("./blocchi-zona")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local addPart, addBlob, addPole = blocks.addPart, blocks.addBlob, blocks.addPole
local addMovingGroup, setMotion = blocks.addMovingGroup, blocks.setMotion
local random = blocks.random

local ZONE_ID = "RainbowVoid"
local FOLDER = "src/ReplicatedStorage/Assets"
local LENGTH = 300
local MODULE_COUNT = 134
-- Distanze dal centro della strada.
local WALK_START, WALK_WIDTH = 41, 20
local FRONT, MIDDLE, FAR = 86, 205, 400

local RAINBOW = { "#FF5A6A", "#FF9F3F", "#FFD84A", "#5AE08A", "#4AD8E8", "#5A9BFF", "#C87AFF" }
local PASTEL = { "#FFC9D0", "#FFE0BD", "#FFF2BF", "#C9F5DA", "#C6F2F8", "#CBDFFF", "#E8CFFF" }
local WHITE = "#FFFFFF"

local function getColor(list, index)
	return list[(index - 1) % #list + 1]
end

local function rotate(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y), math.rad(z))
end

-- Cubo in equilibrio su uno spigolo, che gira su sé stesso, con il nucleo luminoso che spunta.
local function addGem(parent, x, y, z, size, index)
	local pivot = CFrame.new(x, y, z)
	local gem = addMovingGroup(parent, "Gem", "Spin", pivot)
	local frame = pivot * rotate(35.26, 0, 45)
	addPart(gem, "GemBody", Vector3.new(size, size, size), frame, getColor(RAINBOW, index))
	for axis = 1, 3 do
		local long, thin = size * 1.06, size * 0.62
		local bar = Vector3.new(
			if axis == 1 then long else thin,
			if axis == 2 then long else thin,
			if axis == 3 then long else thin
		)
		addPart(gem, "GemCore", bar, frame, WHITE, true)
	end
end

-- Arcobaleno in piedi, visto di fronte da chi arriva: sette fasce, ognuna di pochi tratti dritti.
local function addRainbowArch(parent, x, z, radius, turn)
	local origin = CFrame.new(x, 0, z) * rotate(0, turn, 0)
	local segments = 8
	local thickness = radius * 0.075
	for band, colorHex in RAINBOW do
		local bandRadius = radius - (band - 0.5) * thickness
		local length = 2 * (bandRadius + thickness / 2) * math.tan(math.pi / segments / 2)
		for segment = 1, segments do
			addPart(
				parent,
				"ArchBand",
				Vector3.new(thickness, length, thickness * 1.6),
				origin
					* rotate(0, 0, (segment - 0.5) * 180 / segments)
					* CFrame.new(bandRadius, 0, 0),
				colorHex
			)
		end
	end
end

-- Prisma triangolare in piedi: due cunei schiena contro schiena, con una lama di luce in mezzo.
local function addPrism(parent, x, y, z, width, height, turn, index, motion)
	local pivot = CFrame.new(x, y, z) * rotate(0, turn, 0)
	local prism = addMovingGroup(parent, "Prism", motion or "Bob", pivot)
	for side = -1, 1, 2 do
		addPart(
			prism,
			"PrismHalf",
			Vector3.new(width * 0.4, height, width / 2),
			pivot * rotate(0, side * 90, 0) * CFrame.new(0, height / 2, -width / 4),
			getColor(RAINBOW, if side > 0 then index else index + 1),
			false,
			"WedgePart"
		)
	end
	addPart(
		prism,
		"PrismLight",
		Vector3.new(width * 0.05, height * 1.04, width * 0.46),
		pivot * CFrame.new(0, height * 0.52, 0),
		WHITE,
		true
	)
end

-- Scala che sale nel vuoto, senza arrivare da nessuna parte.
local function addStairs(parent, x, z, direction, count, rise)
	for step = 1, count do
		addPart(
			parent,
			"Stair",
			Vector3.new(34, 5, 13),
			CFrame.new(x + step * 1.5 * direction, step * rise, z - step * 12),
			getColor(RAINBOW, step)
		)
	end
	addBlob(
		parent,
		"StairOrb",
		Vector3.new(16, 16, 16),
		CFrame.new(x + count * 1.5 * direction, count * rise + 14, z - count * 12),
		WHITE,
		true
	)
end

-- Torre di forme una sull'altra, come un gioco di costruzioni.
local function addTotem(parent, x, z, scale, index)
	local base = CFrame.new(x, 0, z)
	local unit = 15 * scale
	local cube = Vector3.new(unit, unit, unit)
	addPart(
		parent,
		"TotemCube",
		cube,
		base * CFrame.new(0, unit * 0.5, 0) * rotate(0, 20, 0),
		getColor(RAINBOW, index)
	)
	addPole(
		parent,
		"TotemDisc",
		unit * 1.3,
		unit * 0.35,
		base * CFrame.new(0, unit * 1.17, 0),
		WHITE
	)
	addBlob(
		parent,
		"TotemBall",
		cube * 1.05,
		base * CFrame.new(0, unit * 1.85, 0),
		getColor(RAINBOW, index + 2)
	)
	addGem(parent, x, unit * 3.1, z, unit * 0.62, index + 4)
end

-- Cornici quadrate una dentro l'altra, girate un po' di più ogni volta: sembrano un tunnel.
local function addFrames(parent, x, y, z, size, count)
	for ring = 1, count do
		local pivot = CFrame.new(x, y, z - ring * 11) * rotate(0, 0, ring * 12)
		local group = addMovingGroup(parent, "Frame", "Roll", pivot, ring / count)
		local length = size - ring * size * 0.09
		for edge = 0, 3 do
			addPart(
				group,
				"FrameEdge",
				Vector3.new(length, 3.4, 3.4),
				pivot * rotate(0, 0, edge * 90) * CFrame.new(0, length / 2 - 1.7, 0),
				getColor(RAINBOW, ring),
				ring % 2 == 0
			)
		end
	end
end

-- Cubi che salgono a spirale attorno a una colonna di luce.
local function addSpiral(parent, x, z, radius, height, count)
	local beam = addPole(parent, "LightColumn", 9, height, CFrame.new(x, height / 2, z), WHITE, true)
	beam.Transparency = 0.35
	for step = 1, count do
		local size = radius * (0.5 - 0.2 * step / count)
		addPart(
			parent,
			"SpiralCube",
			Vector3.new(size, size, size),
			CFrame.new(x, height * step / count, z)
				* rotate(0, step * 47, 0)
				* CFrame.new(radius, 0, 0)
				* rotate(step * 20, 0, step * 31),
			getColor(RAINBOW, step)
		)
	end
end

-- Cubi sospesi in ordine, che vanno su e giù a onda.
local function addGrid(parent, x, z, columns, rows, gap, direction)
	for column = 1, columns do
		for row = 1, rows do
			local size = 13 - row * 1.3
			local cube = addPart(
				parent,
				"GridCube",
				Vector3.new(size, size, size),
				CFrame.new(x + direction * row * gap * 0.7, 6 + row * gap * 0.8, z - column * gap),
				getColor(RAINBOW, column + row)
			)
			setMotion(cube, "Bob", (column / columns + row / rows) % 1)
		end
	end
end

-- Anelli sospesi, fatti di tratti dritti, che girano su sé stessi.
local function addRing(parent, x, y, z, radius, index)
	local pivot = CFrame.new(x, y, z)
	local ring = addMovingGroup(parent, "Ring", "Spin", pivot)
	local segments = 12
	local length = 2 * radius * math.tan(math.pi / segments) * 1.06
	for segment = 1, segments do
		addPart(
			ring,
			"RingSegment",
			Vector3.new(radius * 0.16, length, radius * 0.16),
			pivot * rotate(0, 0, segment * 360 / segments) * CFrame.new(radius, 0, 0),
			getColor(RAINBOW, index + math.floor((segment - 1) / 2))
		)
	end
end

-- Forme enormi e chiare all'orizzonte: danno profondità senza coprire i colori vicini.
local function addHorizon(parent, seedIndex)
	for side = -1, 1, 2 do
		for slot = 1, 3 do
			local z = -LENGTH * (slot - 0.5) / 3
			local x = side * (FAR + random(-50, 60))
			local height = random(210, 330)
			local colorHex = getColor(PASTEL, seedIndex + slot * 2 + (if side > 0 then 1 else 0))
			local shape = (seedIndex + slot + (if side > 0 then 1 else 0)) % 3
			if shape == 0 then
				addPole(parent, "FarColumn", 74, height, CFrame.new(x, height / 2, z), colorHex)
			elseif shape == 1 then
				local size = math.min(height * 0.62, 150)
				addBlob(
					parent,
					"FarBall",
					Vector3.new(size, size, size),
					CFrame.new(x, height - size / 2, z),
					colorHex
				)
			else
				for half = -1, 1, 2 do
					addPart(
						parent,
						"FarPyramid",
						Vector3.new(60, height, 70),
						CFrame.new(x, height / 2, z)
							* rotate(0, half * 90, 0)
							* CFrame.new(0, 0, -35),
						colorHex,
						false,
						"WedgePart"
					)
				end
			end
		end
	end
end

-- Il bordo strada è una tastiera di tasti colorati: passandoci sopra si sente la velocità.
local function addKeys(parent, shift)
	local count = 14
	local length = LENGTH / count
	for side = -1, 1, 2 do
		for key = 1, count do
			addPart(
				parent,
				"Key",
				Vector3.new(WALK_WIDTH, 1.2, length - 2.4),
				CFrame.new(side * (WALK_START + WALK_WIDTH / 2), 0.3, -(key - 0.5) * length),
				getColor(RAINBOW, key + shift)
			)
		end
	end
end

-- Forme basse sul bordo strada, tra un oggetto grande e l'altro.
local function addSmallShapes(parent, side, startIndex)
	for index = 1, 5 do
		local z = -LENGTH * (index - 0.5) / 5
		local x = side * (WALK_START + 11)
		local colorHex = getColor(RAINBOW, startIndex + index * 3)
		if index % 2 == 0 then
			local ball = addBlob(
				parent,
				"SmallBall",
				Vector3.new(9, 9, 9),
				CFrame.new(x, 6, z),
				colorHex
			)
			setMotion(ball, "Hop", index / 5)
		else
			addPole(parent, "SmallPole", 3, 13, CFrame.new(x, 7, z), WHITE)
			addPart(
				parent,
				"SmallCube",
				Vector3.new(7, 7, 7),
				CFrame.new(x, 16, z) * rotate(0, 45, 0),
				colorHex,
				true
			)
		end
	end
end

-- Un modello di Vector a lato della strada, girato verso chi arriva.
local function addGiant(parent, id, side, x, z)
	blocks.addVectorModel(
		parent,
		ZONE_ID .. id,
		CFrame.new(side * x, 0, z) * rotate(0, 180 - side * 20, 0)
	)
end

-- Per ogni modulo ciò che ha di diverso: bordo strada e orizzonte li hanno tutti.
local MODULES = {
	RainbowVoid01 = function(model)
		for side = -1, 1, 2 do
			addRainbowArch(model, side * MIDDLE, -170, 92, side * -18)
			addTotem(model, side * FRONT, -70, 1, 2 + side)
			addPrism(model, side * (FRONT + 4), 4, -240, 38, 50, side * 20, 4 + side)
		end
	end,
	RainbowVoid02 = function(model)
		addStairs(model, -FRONT - 6, -40, -1, 12, 7)
		addSpiral(model, MIDDLE, -160, 38, 170, 16)
		for index = 1, 3 do
			addTotem(model, FRONT, 15 - index * 90, 0.8 + index * 0.12, index * 2)
		end
		addRing(model, -MIDDLE - 30, 110, -210, 62, 1)
	end,
	RainbowVoid03 = function(model)
		addGrid(model, 72, -20, 9, 4, 27, 1)
		addFrames(model, -MIDDLE + 15, 80, -60, 120, 7)
		for index = 1, 3 do
			addGem(model, -FRONT, 24 + index * 5, 10 - index * 85, 21, index * 2)
		end
	end,
	-- Il prisma gigante che scompone la luce.
	RainbowVoid04 = function(model)
		addGiant(model, "Prism", -1, MIDDLE, -150)
		for index = 1, 4 do
			addPrism(model, FRONT, 4, 30 - index * 70, 30, 34 + index * 6, 15, index * 2)
		end
		addRing(model, MIDDLE, 96, -150, 58, 3)
	end,
	RainbowVoid05 = function(model)
		for index = 1, 2 do
			addRainbowArch(model, -MIDDLE + 70, 20 - index * 120, 46, 24)
			addRainbowArch(model, MIDDLE - 70, -40 - index * 105, 46, -24)
		end
	end,
	RainbowVoid06 = function(model)
		addSpiral(model, -MIDDLE, -90, 34, 150, 14)
		addSpiral(model, MIDDLE - 10, -210, 40, 190, 16)
		addStairs(model, FRONT + 4, -20, 1, 10, 6)
		for index = 1, 3 do
			addTotem(model, -FRONT, 5 - index * 88, 1.1 - index * 0.1, index * 3)
		end
	end,
	RainbowVoid07 = function(model)
		addGrid(model, -72, -20, 9, 4, 27, -1)
		addFrames(model, MIDDLE - 15, 84, -130, 130, 7)
		for index = 1, 3 do
			addPrism(model, FRONT, 6, 20 - index * 88, 34, 46, -25, index * 2 + 1, "Spin")
		end
	end,
	RainbowVoid08 = function(model)
		for side = -1, 1, 2 do
			for index = 1, 3 do
				local z = 5 - index * 90 + side * 15
				addGem(model, side * (FRONT + index * 4), 26 + index * 6, z, 24, index * 2 + side)
			end
			addRing(model, side * MIDDLE, 105, -150, 70, 4 + side)
			addRing(model, side * MIDDLE, 105, -150, 40, 1 + side)
		end
	end,
}

-- Le schegge della strada che si dissolve: lastre che si staccano, salgono e diventano bianche.
local function addShards(model, startIndex)
	for side = -1, 1, 2 do
		for index = 1, 22 do
			local distance = random(0, 1)
			local size = random(7, 17) * (1 - distance * 0.35)
			local shard = addPart(
				model,
				"Shard",
				Vector3.new(size, 1.4, size),
				CFrame.new(
					side * (WALK_START + 12 + distance * 110),
					random(0, 6) + distance * random(20, 95),
					-random(16, LENGTH - 16)
				) * rotate(random(-35, 35), random(0, 90), random(-35, 35)),
				if index % 3 == 0 then WHITE else getColor(RAINBOW, startIndex + index),
				index % 3 == 0
			)
			setMotion(shard, "Bob")
		end
		for index = 1, 3 do
			local height = random(240, 340)
			local column = addPole(
				model,
				"LightColumn",
				random(8, 18),
				height,
				CFrame.new(
					side * (MIDDLE + random(-35, 90)),
					height / 2 - 20,
					40 - index * 92
				),
				getColor(PASTEL, startIndex + index * 2),
				true
			)
			column.Transparency = 0.45
		end
	end
end

for index = 9, 12 do
	MODULES[`RainbowVoid{if index < 10 then "0" else ""}{index}`] = function(model)
		addShards(model, index)
		local side = if index % 2 == 0 then 1 else -1
		addGem(model, side * 100, 62, -90, 26, index)
		addRing(model, -side * 190, 120, -190, 52, index)
	end
end

-- Il monumento chiude la strada: attorno solo luce.
MODULES.RainbowVoid13 = function(model)
	addShards(model, 3)
	blocks.addVectorModel(model, "RainbowVoidMonument", CFrame.new(0, 0, -170) * rotate(0, 180, 0))
end

local names = {}
for name in MODULES do
	table.insert(names, name)
end
table.sort(names)
for index, name in names do
	blocks.setSeed(4099 * index)
	local model = blocks.createModel(name, LENGTH)
	if index <= 8 then
		addKeys(model, index * 2)
		addSmallShapes(model, -1, index)
		addSmallShapes(model, 1, index + 3)
		addHorizon(model, index)
	end
	MODULES[name](model)
	blocks.save(model, `{FOLDER}/ZoneModules/{name}.rbxm`)
end

-- La zona intera, semplificata, per le viste dall'alto: strisce arcobaleno e archi enormi. Parte
-- dall'origine e si estende verso -Z come i moduli.
local ZONE_LENGTH = LENGTH * MODULE_COUNT
-- Un blocco di Roblox non supera i 2048 studs.
local STRIP_COUNT = 21
blocks.setSeed(2718)
local strip = blocks.createModel(ZONE_ID, ZONE_LENGTH)
for index = 1, STRIP_COUNT do
	local length = ZONE_LENGTH / STRIP_COUNT
	local z = -(index - 0.5) * length
	addPart(strip, "Ground", Vector3.new(1000, 1, length), CFrame.new(0, -1, z), "#F5F0FF")
	addPart(
		strip,
		"Road",
		Vector3.new(120, 1, length),
		CFrame.new(0, 0, z),
		getColor(RAINBOW, index),
		true
	)
	local side = if index % 2 == 0 then 1 else -1
	local height = random(300, 620)
	addPole(
		strip,
		"Column",
		150,
		height,
		CFrame.new(-side * 350, height / 2, z),
		getColor(PASTEL, index)
	)
	if index % 3 == 0 then
		addRainbowArch(strip, side * 330, z, 300, 0)
	end
end
blocks.addVectorModel(
	strip,
	"RainbowVoidMonument",
	CFrame.new(0, 0, 170 - ZONE_LENGTH) * rotate(0, 180, 0),
	2
)
blocks.save(strip, `{FOLDER}/MapLOD/{ZONE_ID}.rbxm`)

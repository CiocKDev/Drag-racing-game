-- Trasforma i modelli importati in Studio in pezzi pronti per una zona:
--   lune run scripts/prepara-zona TropicalBeach
-- Scrive blender/<Id>.rbxm, che costruisci-<zona>.luau mette nei moduli, e i souvenir in
-- src/ReplicatedStorage/Assets/Souvenirs. Poi va lanciato costruisci-<zona>.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local importedModel = require("./modello-importato")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Instance = roblox.Instance
local setUpPart, toVector = importedModel.setUpPart, importedModel.toVector

-- sign: il testo del pannello e se guarda chi arriva (il retro di Roblox) o la strada (il davanti).
-- groups: i pezzi che si muovono insieme attorno a un punto messo in Blender.
local MODELS = {
	NeonCityCrane = {
		groups = {
			HangingCar = {
				motion = "Swing",
				point = "HangPoint",
				parts = { "HangingBody", "HangingDark", "HangingNeon" },
			},
		},
	},
	NeonCityGate = {
		sign = { textId = "City", facesBack = true },
		groups = {
			LeftTurbine = { motion = "Roll", point = "TurbineLeftPivot", parts = { "TurbineLeft" } },
			RightTurbine = {
				motion = "Roll",
				point = "TurbineRightPivot",
				parts = { "TurbineRight" },
			},
		},
	},
	NeonCityGarage = { sign = { textId = "Garage" }, groups = {} },
	NeonCityTower = {
		sign = { textId = "Tower" },
		groups = {
			Speedometer = { motion = "Rev", point = "NeedlePivot", parts = { "Needle" } },
		},
	},
	NeonCityNoodles = {
		sign = { textId = "Noodles" },
		groups = {
			LiftedNoodles = {
				motion = "Bob",
				point = "NoodlesPivot",
				parts = { "Noodles", "Chopsticks" },
			},
		},
	},
	TropicalBeachWave = {
		groups = {
			SurfingCrab = {
				motion = "Swing",
				point = "CrabPoint",
				parts = { "CrabShell", "CrabEyes", "CrabBoard" },
			},
		},
	},
	TropicalBeachCoconutBar = {
		sign = { textId = "CoconutBar" },
		groups = {
			Umbrella = {
				motion = "Spin",
				point = "UmbrellaPoint",
				parts = { "UmbrellaMain", "UmbrellaStripes", "UmbrellaPole" },
			},
		},
	},
	TropicalBeachSurfShop = {
		sign = { textId = "SurfShop" },
		groups = {
			RoofBoard = {
				motion = "Turn",
				point = "RoofBoardPoint",
				parts = { "RoofBoardMain", "RoofBoardStripes" },
			},
		},
	},
	TropicalBeachCastle = {
		groups = {
			CastleCrab = {
				motion = "Bob",
				point = "CastleCrabPoint",
				parts = { "CastleCrabShell", "CastleCrabEyes" },
			},
		},
	},
}
local SOUVENIR_FOLDER = "src/ReplicatedStorage/Assets/Souvenirs"

local function createRoot(parent, cframe)
	local root = Instance.new("Part")
	root.Name = "Root"
	setUpPart(root)
	root.CastShadow = false
	root.Transparency = 1
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.CFrame = cframe
	root.Parent = parent
	parent.PrimaryPart = root
end

local function save(model, path)
	fs.writeFile(path, roblox.serializeModel({ model }))
	print(path)
end

local zoneId = process.args[1]
assert(zoneId, "Uso: lune run scripts/prepara-zona <id zona>")

for modelId, setup in MODELS do
	if string.sub(modelId, 1, #zoneId) ~= zoneId then
		continue
	end
	local parts, info = importedModel.load(modelId)
	local model = Instance.new("Model")
	model.Name = modelId
	createRoot(model, CFrame.new())
	for name, part in parts do
		part.CastShadow = false
		part.Parent = model
		if name == "SignPanel" then
			-- Un blocco normale: su una faccia sottilissima la scritta sfarfallerebbe.
			local side = if setup.sign.facesBack then 1 else -1
			local size = toVector(info.parts.SignPanel.size)
			local board = Instance.new("Part")
			board.Name = "SignBoard"
			setUpPart(board)
			board.CastShadow = false
			board.Color = part.Color
			board.Size = Vector3.new(size.X, size.Y, size.Z + 0.4)
			board.CFrame = CFrame.new(toVector(info.parts.SignPanel.center))
				* CFrame.new(0, 0, side * 0.1)
				* CFrame.Angles(0, if setup.sign.facesBack then 0 else math.pi, 0)
			board:SetAttribute("SignText", setup.sign.textId)
			board.Parent = model
			part:Destroy()
		end
	end
	for groupName, group in setup.groups do
		local groupModel = Instance.new("Model")
		groupModel.Name = groupName
		groupModel:SetAttribute("Motion", group.motion)
		groupModel:SetAttribute("MotionPhase", 0)
		groupModel.Parent = model
		createRoot(groupModel, CFrame.new(toVector(info.points[group.point])))
		for _, name in group.parts do
			parts[name].Parent = groupModel
		end
	end
	save(model, `blender/{modelId}.rbxm`)
end

-- Ogni souvenir è un modello a sé, con il centro sull'origine.
local parts, info = importedModel.load(`{zoneId}Souvenirs`)
local toys = {}
for name in parts do
	local toyId = string.match(name, "^(%w+)_")
	local toy = toys[toyId] or { names = {}, low = nil, high = nil }
	toys[toyId] = toy
	table.insert(toy.names, name)
	local center, half = toVector(info.parts[name].center), toVector(info.parts[name].size) / 2
	toy.low = if toy.low then toy.low:Min(center - half) else center - half
	toy.high = if toy.high then toy.high:Max(center + half) else center + half
end
for toyId, toy in toys do
	local model = Instance.new("Model")
	model.Name = toyId
	createRoot(model, CFrame.new())
	local center = (toy.low + toy.high) / 2
	for _, name in toy.names do
		parts[name].CFrame = CFrame.new(-center) * parts[name].CFrame
		parts[name].Parent = model
	end
	save(model, `{SOUVENIR_FOLDER}/{toyId}.rbxm`)
end

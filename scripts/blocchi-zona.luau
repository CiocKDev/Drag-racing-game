-- Blocchi comuni agli script costruisci-<zona>: pezzi già pronti per la strada, gruppi animati, insegne,
-- modelli di Vector e salvataggio. I numeri casuali sono ripetibili: a ogni lancio la zona è uguale.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local CFrame, Color3, Vector3 = roblox.CFrame, roblox.Color3, roblox.Vector3
local Enum, Instance = roblox.Enum, roblox.Instance

local DARK = "#1A1433"

local blocks = {}

local seed = 1
function blocks.setSeed(value)
	seed = value
end
function blocks.random(low, high)
	seed = (seed * 16807) % 2147483647
	return low + (high - low) * seed / 2147483647
end
function blocks.pick(list)
	return list[math.floor(blocks.random(0, #list - 0.001)) + 1]
end

function blocks.addPart(parent, name, size, cframe, colorHex, isNeon, className)
	local part = Instance.new(className or "Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.CFrame = cframe
	part.Color = Color3.fromHex(colorHex)
	part.Material = if isNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	-- Le ombre di centinaia di pezzi costano molto sui telefoni.
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- Una forma tonda schiacciata a piacere: le Ball di Roblox sono solo sfere perfette.
function blocks.addBlob(parent, name, size, cframe, colorHex, isNeon)
	local part = blocks.addPart(parent, name, size, cframe, colorHex, isNeon)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

-- Cilindro in piedi: cframe è il suo centro.
function blocks.addPole(parent, name, diameter, height, cframe, colorHex, isNeon)
	local part = blocks.addPart(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		cframe * CFrame.Angles(0, 0, math.pi / 2),
		colorHex,
		isNeon
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

function blocks.setMotion(instance, motion, phase)
	instance:SetAttribute("Motion", motion)
	instance:SetAttribute("MotionPhase", phase or blocks.random(0, 1))
	return instance
end

local function addRoot(parent, size, cframe)
	local root = blocks.addPart(parent, "Root", size, cframe, DARK)
	root.Transparency = 1
	parent.PrimaryPart = root
end

-- Un gruppo che si muove tutto insieme attorno a pivot.
function blocks.addMovingGroup(parent, name, motion, pivot, phase)
	local group = Instance.new("Model")
	group.Name = name
	group.Parent = parent
	addRoot(group, Vector3.new(0.2, 0.2, 0.2), pivot)
	return blocks.setMotion(group, motion, phase)
end

local TEXTURES = {
	smoke = "rbxasset://textures/particles/smoke_main.dds",
	sparkles = "rbxasset://textures/particles/sparkles_main.dds",
}

-- Uno spruzzo verso l'alto, o verso il basso con falls, da part, quando il movimento dell'attrazione arriva a
-- moment (da 0 a 1). Le particelle seguono il pezzo, perché l'attrazione può accompagnare l'auto.
function blocks.addBurst(part, moment, options)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = options.name
	emitter.Enabled = false
	emitter.LockedToPart = true
	emitter.EmissionDirection = if options.falls then Enum.NormalId.Bottom else Enum.NormalId.Top
	emitter.Texture = TEXTURES[options.texture]
	local keypoints = {}
	for index, hex in options.hexes do
		table.insert(
			keypoints,
			roblox.ColorSequenceKeypoint.new(
				(index - 1) / (#options.hexes - 1),
				Color3.fromHex(hex)
			)
		)
	end
	emitter.Color = roblox.ColorSequence.new(keypoints)
	emitter.Size = roblox.NumberSequence.new({
		roblox.NumberSequenceKeypoint.new(0, options.size * 0.5),
		roblox.NumberSequenceKeypoint.new(0.3, options.size),
		roblox.NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = roblox.NumberSequence.new(0.1)
	emitter.LightInfluence = 0
	emitter.Lifetime = roblox.NumberRange.new(options.lifetime * 0.6, options.lifetime)
	emitter.Speed = roblox.NumberRange.new(options.speed * 0.45, options.speed)
	emitter.SpreadAngle = roblox.Vector2.new(38, 38)
	emitter.Rotation = roblox.NumberRange.new(0, 360)
	-- Salgono e ricadono entro la loro durata.
	emitter.Acceleration = Vector3.new(0, -options.speed * 1.5 / options.lifetime, 0)
	emitter:SetAttribute("BurstAt", moment)
	emitter:SetAttribute("BurstCount", options.count)
	emitter.Parent = part
end

-- Insegna rivolta verso chi arriva: il gioco ci scrive il testo di Texts.SCENERY_SIGNS.
function blocks.addSign(parent, textId, center, width, height, frameHex, boardHex)
	blocks.addPart(
		parent,
		"SignFrame",
		Vector3.new(width + 2, height + 2, 1),
		CFrame.new(center - Vector3.new(0, 0, 0.6)),
		frameHex
	)
	local board = blocks.addPart(
		parent,
		"SignBoard",
		Vector3.new(width, height, 1),
		CFrame.new(center),
		boardHex
	)
	board:SetAttribute("SignText", textId)
end

-- Un modello fatto con Vector, preparato da prepara-zona.luau. placement è il suo posto nel modulo.
-- nil se il modello non c'è ancora: il posto resta libero.
function blocks.addVectorModel(parent, modelId, placement, scale)
	local path = `blender/{modelId}.rbxm`
	if not fs.isFile(path) then
		print(`AVVISO: manca {path}, il suo posto resta vuoto`)
		return nil
	end
	local factor = scale or 1
	local model = roblox.deserializeModel(fs.readFile(path))[1]
	for _, instance in model:GetDescendants() do
		if instance:IsA("BasePart") then
			local position = instance.CFrame.Position
			local rotation = instance.CFrame - position
			instance.Size *= factor
			instance.CFrame = placement * CFrame.new(position * factor) * rotation
		end
	end
	model.Parent = parent
	return model
end

-- Modello con il pivot sull'origine, che si estende verso -Z.
function blocks.createModel(name, lengthStuds)
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("LengthStuds", lengthStuds)
	addRoot(model, Vector3.new(1, 1, 1), CFrame.new())
	return model
end

function blocks.save(model, path)
	fs.writeFile(path, roblox.serializeModel({ model }))
	local partCount = 0
	for _, instance in model:GetDescendants() do
		if instance:IsA("BasePart") then
			partCount += 1
		end
	end
	print(`{model.Name}: {partCount} pezzi`)
end

return blocks

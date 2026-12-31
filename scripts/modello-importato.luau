-- Legge un modello importato in Studio e lo riporta a scala, posizione e colori di Blender. Lo usano
-- prepara-auto.luau e prepara-zona.luau. Servono build/<Id>-studio.rbxm (salvato da Studio) e
-- build/<Id>.json (da esporta-auto.py).

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local CFrame, Color3, Vector3 = roblox.CFrame, roblox.Color3, roblox.Vector3
local Enum = roblox.Enum

-- Studs di differenza accettati tra un pezzo importato e lo stesso pezzo in Blender.
local TOLERANCE = 0.05
-- Ritardo tra un'onda e la successiva, in parti di battito.
local WAVE_DELAY = 0.2

local function toVector(values)
	return Vector3.new(values[1], values[2], values[3])
end

local function setUpPart(part)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

-- Coni delle casse (SpeakerCone) e onde di bassi (Wave) pulsano a ritmo. Un'onda parte dopo l'altra: Wave2
-- è in ritardo su Wave1.
local function setPulse(part, name)
	local waveNumber = string.match(name, "^Wave(%d)")
	if waveNumber then
		part:SetAttribute("Pulse", ((tonumber(waveNumber) - 1) * WAVE_DELAY) % 1)
	elseif string.find(name, "SpeakerCone", 1, true) then
		part:SetAttribute("Pulse", 0)
	end
end

-- Restituisce i pezzi per nome, già sistemati, e info con parts e points di Blender.
local function load(modelId)
	local info = serde.decode("json", fs.readFile(`build/{modelId}.json`))
	local importedParts, partCount = {}, 0
	for _, root in roblox.deserializeModel(fs.readFile(`build/{modelId}-studio.rbxm`)) do
		local instances = root:GetDescendants()
		table.insert(instances, root)
		for _, instance in instances do
			if instance:IsA("MeshPart") then
				assert(info.parts[instance.Name], `Pezzo sconosciuto: {instance.Name}`)
				assert(not importedParts[instance.Name], `Pezzo doppio: {instance.Name}`)
				importedParts[instance.Name] = instance
				partCount += 1
			end
		end
	end
	for name in info.parts do
		assert(importedParts[name], `Manca il pezzo {name}`)
	end

	-- Studio può importare con un'altra scala, girato o lontano dall'origine: si confrontano le posizioni
	-- con quelle di Blender per trovare la trasformazione che le rimette a posto.
	local function getAverage(getPosition)
		local sum = Vector3.zero
		for name in info.parts do
			sum += getPosition(name)
		end
		return sum / partCount
	end
	local function getExpected(name)
		return toVector(info.parts[name].center)
	end
	local function getImported(name)
		return importedParts[name].CFrame.Position
	end
	local expectedAverage, importedAverage = getAverage(getExpected), getAverage(getImported)
	local expectedSpread, importedSpread = 0, 0
	for name in info.parts do
		expectedSpread += (getExpected(name) - expectedAverage).Magnitude
		importedSpread += (getImported(name) - importedAverage).Magnitude
	end
	local scale = expectedSpread / importedSpread

	local bestError, bestTurn = math.huge, CFrame.new()
	for quarter = 0, 3 do
		local turn = CFrame.Angles(0, quarter * math.pi / 2, 0)
		local worst = 0
		for name in info.parts do
			local position = turn * ((getImported(name) - importedAverage) * scale)
				+ expectedAverage
			worst = math.max(worst, (position - getExpected(name)).Magnitude)
		end
		if worst < bestError then
			bestError, bestTurn = worst, turn
		end
	end
	assert(bestError < TOLERANCE, `I pezzi non combaciano con Blender: errore di {bestError} studs`)

	for name, part in importedParts do
		local partInfo = info.parts[name]
		local rotation = part.CFrame - part.CFrame.Position
		part:ClearAllChildren()
		setUpPart(part)
		part.CFrame = CFrame.new(getExpected(name)) * bestTurn * rotation
		part.Size *= scale
		part.Color = Color3.fromHex(partInfo.color)
		part.Material = if partInfo.isNeon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
	print(`{modelId}: {partCount} pezzi, scala {scale}, errore massimo {bestError} studs`)
	return importedParts, info
end

return { load = load, setPulse = setPulse, setUpPart = setUpPart, toVector = toVector }

-- Trasforma un modello importato in Studio in un effetto pronto per il gioco:
--   lune run scripts/prepara-vfx NitroBottle
-- Legge build/<Id>-studio.rbxm (salvato da Studio) e build/<Id>.json (da esporta-auto.py), e scrive
-- src/ReplicatedStorage/Assets/VFX/<Id>.rbxm con il pivot nell'origine di Blender.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local importedModel = require("./modello-importato")

local modelId = assert(process.args[1], "Manca l'id del modello")
local importedParts = importedModel.load(modelId)

local model = roblox.Instance.new("Model")
model.Name = modelId
for _, part in importedParts do
	part.CastShadow = false
	part.Parent = model
	if not model.PrimaryPart then
		part.PivotOffset = part.CFrame:Inverse()
		model.PrimaryPart = part
	end
end

local path = `src/ReplicatedStorage/Assets/VFX/{modelId}.rbxm`
fs.writeFile(path, roblox.serializeModel({ model }))
print(path)

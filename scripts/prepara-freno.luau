-- Trasforma il modello importato in Studio nel modo di fermarsi di un'auto (GDD 8.2):
--   lune run scripts/prepara-freno Bubble
-- Legge build/<Id auto>Brake-studio.rbxm (salvato da Studio) e build/<Id auto>Brake.json (da
-- esporta-auto.py), e scrive src/ReplicatedStorage/Assets/Brakes/<Id auto>.rbxm con il pivot
-- nell'origine di Blender, dove si lega alla coda.

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local importedModel = require("./modello-importato")

local carId = assert(process.args[1], "Manca l'id dell'auto")
local importedParts = importedModel.load(`{carId}Brake`)

local brake = roblox.Instance.new("Model")
brake.Name = carId
for name, part in importedParts do
	part.CastShadow = false
	importedModel.setPulse(part, name)
	part.Parent = brake
	if not brake.PrimaryPart then
		part.PivotOffset = part.CFrame:Inverse()
		brake.PrimaryPart = part
	end
end

local path = `src/ReplicatedStorage/Assets/Brakes/{carId}.rbxm`
fs.writeFile(path, roblox.serializeModel({ brake }))
print(path)

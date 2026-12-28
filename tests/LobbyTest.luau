-- Controlla che la lobby resti al suo posto rispetto alla strada, che è lunga quanto dice ZoneConfig.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local RaceMath = require("../src/ReplicatedStorage/Shared/RaceMath")

local function readParts(fileName: string)
	local model = serde.decode("json", fs.readFile(`src/Workspace/Lobby/{fileName}.model.json`))
	local parts = {}
	for _, child in model.children do
		parts[child.name] = child.properties
	end
	return parts
end

return {
	["la lobby è subito dietro il via, fuori dalla vista di chi corre"] = function()
		for _, fileName in { "Plaza", "Garage" } do
			for name, part in readParts(fileName) do
				local startZ = part.CFrame[3] - part.Size[3] / 2
				local studsBehind = startZ - RaceMath.getRoadZ(0)
				-- La telecamera della corsa sta 24 studs dietro l'auto.
				assert(studsBehind > 40, `{fileName}.{name} è troppo avanti: {studsBehind}`)
				assert(studsBehind < 250, `{fileName}.{name} è lontano dal via: {studsBehind}`)
			end
		end
	end,

	["ogni auto ha la sua pedana nel garage, senza toccare le vicine"] = function()
		local spacing = readParts("Garage").Floor.Size[1] / math.ceil(#CarConfig.CAR_LIST / 2)
		assert(spacing > 12, `{spacing} studs per auto: allungare il pavimento del garage`)
	end,
}

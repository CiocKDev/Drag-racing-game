-- Controlla che la lobby resti al suo posto rispetto alla strada, che è lunga quanto dice ZoneConfig.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

local CarConfig = require("../src/ReplicatedStorage/Shared/CarConfig")
local ContainerConfig = require("../src/ReplicatedStorage/Shared/ContainerConfig")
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
		for _, fileName in { "Plaza", "Garage", "Containers" } do
			for name, part in readParts(fileName) do
				local startZ = part.CFrame[3] - part.Size[3] / 2
				local studsBehind = startZ - RaceMath.getRoadZ(0)
				-- La telecamera della corsa sta 24 studs dietro l'auto.
				assert(studsBehind > 40, `{fileName}.{name} è troppo avanti: {studsBehind}`)
				assert(studsBehind < 250, `{fileName}.{name} è lontano dal via: {studsBehind}`)
			end
		end
	end,

	["ogni arco si attraversa da solo e sta dentro il piazzale"] = function()
		local plaza = readParts("Plaza")
		local floorEdge = plaza.Floor.Size[1] / 2
		local previousEnd = -floorEdge
		for _, mode in { "Duel", "Solo", "Multiplayer" } do
			local trigger, board = plaza[`{mode}Trigger`], plaza[`{mode}Board`]
			local left, right = plaza[`{mode}PillarLeft`], plaza[`{mode}PillarRight`]
			assert(trigger.CanCollide == false, `{mode}: l'arco non si attraversa`)
			assert(trigger.CFrame[1] - trigger.Size[1] / 2 >= left.CFrame[1] + left.Size[1] / 2)
			assert(trigger.CFrame[1] + trigger.Size[1] / 2 <= right.CFrame[1] - right.Size[1] / 2)
			local boardStart = board.CFrame[1] - board.Size[1] / 2
			assert(boardStart >= previousEnd + 5, `{mode}: troppo vicino a quello prima`)
			previousEnd = board.CFrame[1] + board.Size[1] / 2
		end
		assert(previousEnd <= floorEdge - 5, "L'ultimo arco esce dal piazzale")
	end,

	["ogni auto ha la sua pedana nel garage, senza toccare le vicine"] = function()
		local spacing = readParts("Garage").Floor.Size[1] / math.ceil(#CarConfig.CAR_LIST / 2)
		assert(spacing > 12, `{spacing} studs per auto: allungare il pavimento del garage`)
	end,

	["ogni container ha il suo posto, con lo spazio per passare"] = function()
		local spacing = readParts("Containers").Floor.Size[3] / #ContainerConfig.CONTAINER_LIST
		assert(spacing > 13, `{spacing} studs per container: allungare il loro pavimento`)
	end,
}

-- Controlla i portali: strada libera, niente nei palazzi e pochi pezzi.

local PortalShape = require("../src/ReplicatedStorage/Shared/PortalShape")
local ZoneConfig = require("../src/ReplicatedStorage/Shared/ZoneConfig")

-- true se il punto sta dentro il pezzo, visto da chi arriva.
local function isInside(piece, x: number, y: number): boolean
	local angle = math.rad(piece.tiltDegrees)
	local fromX, fromY = x - piece.x, y - piece.y
	local localX = fromX * math.cos(angle) + fromY * math.sin(angle)
	local localY = -fromX * math.sin(angle) + fromY * math.cos(angle)
	return math.abs(localX) <= piece.width / 2 and math.abs(localY) <= piece.height / 2
end

local function forEachPortal(visit: (zoneId: string, pieces: { any }) -> ())
	for _, zone in ZoneConfig.ZONES do
		if zone.portal then
			visit(zone.id, PortalShape.getPieces(zone.portal))
		end
	end
end

return {
	["fino a 38 studs dal centro non c'è niente sotto i 40, tranne il velo"] = function()
		forEachPortal(function(zoneId, pieces)
			for _, piece in pieces do
				if piece.role ~= "Veil" then
					for x = -38, 38, 2 do
						for y = 0, 40, 2 do
							assert(not isInside(piece, x, y), `{zoneId}: {piece.role} a {x}, {y}`)
						end
					end
				end
			end
		end)
	end,

	["la cornice sta prima dei palazzi, che iniziano a 62 studs"] = function()
		forEachPortal(function(zoneId, pieces)
			for _, piece in pieces do
				if piece.role == "Frame" then
					for y = 0, 28, 2 do
						assert(not isInside(piece, 62, y) and not isInside(piece, -62, y), zoneId)
					end
				end
			end
		end)
	end,

	["ogni portale ha un velo, i suoi ornamenti e pochi pezzi"] = function()
		forEachPortal(function(zoneId, pieces)
			local counts: { [string]: number } = {}
			for _, piece in pieces do
				counts[piece.role] = (counts[piece.role] or 0) + 1
			end
			assert(counts.Veil == 1 and counts.Frame >= 3 and counts.Ornament > 0, zoneId)
			assert(#pieces <= 60, `{zoneId}: {#pieces} pezzi`)
		end)
	end,

	["la scritta con i metri sta sopra la strada libera"] = function()
		local portal = ZoneConfig.PORTAL
		local center = portal.centerHeight + portal.openingRadius + portal.thickness / 2
		assert(center - portal.boardHeight / 2 > 40)
	end,
}

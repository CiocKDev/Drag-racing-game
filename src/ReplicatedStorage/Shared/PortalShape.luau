--!strict
-- I pezzi di un portale: una cornice a più lati, la sua linea luminosa, gli ornamenti e il velo da
-- attraversare. Modulo puro; li crea RoadLandmarks.

local Types = require("./Types")
local ZoneConfig = require("./ZoneConfig")

-- Gli ornamenti stanno solo in alto: in basso finirebbero nei palazzi.
local FIRST_ORNAMENT_DEGREES = 25
local LAST_ORNAMENT_DEGREES = 155

local PortalShape = {}

local function addOrnaments(pieces: { Types.PortalPiece }, portal: Types.ZonePortal)
	local size = ZoneConfig.PORTAL.ornamentSize
	local sideDegrees = 360 / portal.sides
	local outerRadius = ZoneConfig.PORTAL.openingRadius + ZoneConfig.PORTAL.thickness
	for index = 1, portal.ornamentCount do
		local share = (index - 0.5) / portal.ornamentCount
		local degrees = FIRST_ORNAMENT_DEGREES
			+ (LAST_ORNAMENT_DEGREES - FIRST_ORNAMENT_DEGREES) * share
		-- Il bordo della cornice è più lontano verso gli angoli che a metà di un lato.
		local fromSideCenter = (degrees + sideDegrees / 2) % sideDegrees - sideDegrees / 2
		local radius = outerRadius / math.cos(math.rad(fromSideCenter)) + size * 0.3
		local isSpike = portal.ornament == "Spikes"
		table.insert(
			pieces,
			{
				role = "Ornament",
				shape = if portal.ornament == "Balls" then "Ball" else "Block",
				x = math.cos(math.rad(degrees)) * radius,
				y = ZoneConfig.PORTAL.centerHeight + math.sin(math.rad(degrees)) * radius,
				width = if isSpike then size * 2 else size,
				height = if isSpike then size * 0.35 else size,
				depth = if isSpike then size * 0.35 else size,
				tiltDegrees = if portal.ornament == "Cubes" then degrees + 45 else degrees,
			} :: Types.PortalPiece
		)
	end
end

function PortalShape.getPieces(portal: Types.ZonePortal): { Types.PortalPiece }
	local config = ZoneConfig.PORTAL
	local pieces: { Types.PortalPiece } = {}
	local halfSide = math.pi / portal.sides
	local radius = config.openingRadius + config.thickness / 2
	-- Fino allo spigolo esterno: i lati si toccano senza fessure.
	local length = 2 * (config.openingRadius + config.thickness) * math.tan(halfSide)
	for side = 0, portal.sides - 1 do
		local degrees = side * 360 / portal.sides
		local angle = math.rad(degrees)
		local y = config.centerHeight + math.sin(angle) * radius
		local top = y
			+ math.abs(math.cos(angle)) * length / 2
			+ math.abs(math.sin(angle)) * config.thickness / 2
		-- Quelli tutti sotto l'asfalto non si vedono.
		if top > 0 then
			local x = math.cos(angle) * radius
			table.insert(
				pieces,
				{
					role = "Frame",
					shape = "Block",
					x = x,
					y = y,
					width = config.thickness,
					height = length,
					depth = config.depth,
					tiltDegrees = degrees,
				} :: Types.PortalPiece
			)
			table.insert(
				pieces,
				{
					role = "Glow",
					shape = "Block",
					x = x,
					y = y,
					width = config.thickness * 0.3,
					height = 2 * radius * math.tan(halfSide),
					depth = config.depth + 1,
					tiltDegrees = degrees,
				} :: Types.PortalPiece
			)
		end
	end
	addOrnaments(pieces, portal)
	-- Il velo arriva dentro la cornice, così anche negli angoli non restano buchi.
	local isSquare = portal.sides == 4
	local veilRadius = if isSquare
		then radius
		else math.min(config.openingRadius / math.cos(halfSide) + 0.5, radius + 3.5)
	table.insert(
		pieces,
		{
			role = "Veil",
			shape = if isSquare then "Block" else "Disc",
			x = 0,
			y = config.centerHeight,
			width = 2 * veilRadius,
			height = 2 * veilRadius,
			depth = 0.4,
			tiltDegrees = 0,
		} :: Types.PortalPiece
	)
	return pieces
end

return PortalShape

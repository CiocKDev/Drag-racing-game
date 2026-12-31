--!strict
-- Il portale del Portale Cosmico: un disco scuro con un bordo di luce e un vortice dentro. Grande sulla
-- strada (LuckShow), piccolo sulla mappa in miniatura (MapView). Si crea una volta sola e poi si sposta.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LuckSceneConfig = require(ReplicatedStorage.Shared.LuckSceneConfig)
local TravelMotion = require(ReplicatedStorage.Shared.TravelMotion)

local HOLE_COLOR = Color3.fromRGB(14, 5, 40)
-- Dal viola al ciano.
local FIRST_COLOR = Color3.fromRGB(190, 60, 255)
local LAST_COLOR = Color3.fromRGB(70, 230, 255)
-- Misure rispetto al raggio.
local RING_THICKNESS = 0.13 -- provvisorio
local ARM_LENGTH = 0.42 -- provvisorio
local ARM_THICKNESS = 0.1 -- provvisorio
local HOLE_DEPTH = 0.03 -- provvisorio
-- Più chiuso di così non si vede.
local MIN_OPENNESS = 0.02

export type Portal = {
	model: Model,
	hole: Part,
	pieces: { Part },
}

local CosmicPortal = {}

local function createPart(parent: Instance, name: string, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Parent = parent
	return part
end

-- Nasce fuori dal mondo. Va tolto con portal.model:Destroy().
function CosmicPortal.create(): Portal
	local model = Instance.new("Model")
	model.Name = "CosmicPortal"
	local hole = createPart(model, "Hole", Enum.Material.SmoothPlastic)
	hole.Shape = Enum.PartType.Cylinder
	hole.Color = HOLE_COLOR
	hole.Transparency = 0.08
	local pieces: { Part } = {}
	for index = 1, TravelMotion.getPortalPieceCount() do
		pieces[index] = createPart(model, "Light", Enum.Material.Neon)
	end
	return { model = model, hole = hole, pieces = pieces }
end

-- center è il centro del portale, rivolto lungo Z; openness va da 0, chiuso e nascosto, a 1. Va chiamata a
-- ogni fotogramma finché è aperto: il vortice gira.
function CosmicPortal.update(
	portal: Portal,
	parent: Instance,
	center: CFrame,
	radius: number,
	openness: number,
	seconds: number
)
	local isShown = openness > MIN_OPENNESS
	if (portal.model.Parent ~= nil) ~= isShown then
		portal.model.Parent = if isShown then parent else nil
	end
	if not isShown then
		return
	end
	local size = radius * openness
	portal.hole.Size = Vector3.new(radius * HOLE_DEPTH, size * 2, size * 2)
	-- L'asse di un cilindro è X.
	portal.hole.CFrame = center * CFrame.Angles(0, math.rad(90), 0)
	local ringCount = LuckSceneConfig.PORTAL_RING_PIECES
	local ringLength = 2 * math.pi / ringCount * 1.1
	for index, piece in portal.pieces do
		local x, y, degrees, hue, scale = TravelMotion.getPortalPiece(index, seconds)
		local isRing = index <= ringCount
		local thickness = if isRing then RING_THICKNESS else ARM_THICKNESS * scale
		local length = if isRing then ringLength else ARM_LENGTH * scale
		piece.Size = Vector3.new(thickness, length, thickness) * size
		-- Il colore va e torna: niente salto quando ricomincia.
		piece.Color = FIRST_COLOR:Lerp(LAST_COLOR, 1 - math.abs(2 * hue - 1))
		piece.CFrame = center
			* CFrame.new(x * size, y * size, 0)
			* CFrame.Angles(0, 0, math.rad(degrees))
	end
end

return CosmicPortal

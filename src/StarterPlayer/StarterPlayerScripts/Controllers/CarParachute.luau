--!strict
-- Il paracadute di fine corsa: una cupola a spicchi, metà del colore dell'auto e metà bianchi, legata alla
-- coda con quattro corde. Si crea una volta sola insieme all'auto e resta nascosto finché non si apre.

local GORE_COUNT = 10 -- provvisorio
local RADIUS = 2.8 -- provvisorio
-- Centro della cupola rispetto all'attacco: abbastanza basso da lasciar vedere l'auto.
local CANOPY_CENTER = Vector3.new(0, 1.2, 6) -- provvisorio
local THICKNESS = 0.15
local CORD_THICKNESS = 0.1
local CORD_COLOR = Color3.fromRGB(235, 235, 235)
local WHITE = Color3.new(1, 1, 1)
-- Due file di pezzi: angoli del loro centro e del loro bordo esterno, dalla punta della cupola.
local ROWS = { { center = 25, edge = 46 }, { center = 66, edge = 88 } }
-- Più piccoli di così i pezzi perderebbero le proporzioni.
local MIN_SCALE = 0.1

local CarParachute = {}

local function createPart(parachute: Model, size: Vector3, cframe: CFrame, color: Color3)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Parent = parachute
end

-- Nasce con l'attacco sull'origine e si estende verso +Z, dietro l'auto.
function CarParachute.create(color: Color3): Model
	local parachute = Instance.new("Model")
	parachute.Name = "Parachute"
	for gore = 1, GORE_COUNT do
		local angle = gore / GORE_COUNT * 2 * math.pi
		local side = Vector3.new(math.cos(angle), math.sin(angle), 0)
		local goreColor = if gore % 2 == 0 then color else WHITE
		for _, row in ROWS do
			local slope = math.rad(row.center)
			local outward = side * math.sin(slope) + Vector3.zAxis * math.cos(slope)
			local along = side * math.cos(slope) - Vector3.zAxis * math.sin(slope)
			local center = CANOPY_CENTER + outward * RADIUS
			local width = 2 * math.pi * RADIUS * math.sin(math.rad(row.edge)) / GORE_COUNT
			createPart(
				parachute,
				Vector3.new(width, RADIUS * math.rad(46), THICKNESS),
				CFrame.lookAt(center, center + outward, along),
				goreColor
			)
		end
	end
	for index = 1, 4 do
		local angle = (index - 0.5) * math.pi / 2
		local rim = CANOPY_CENTER + Vector3.new(math.cos(angle), math.sin(angle), 0) * RADIUS
		createPart(
			parachute,
			Vector3.new(CORD_THICKNESS, CORD_THICKNESS, rim.Magnitude),
			CFrame.lookAt(rim / 2, rim),
			CORD_COLOR
		)
	end
	parachute.WorldPivot = CFrame.identity
	return parachute
end

-- attachPoint è la coda dell'auto. openness 0 lo nasconde.
function CarParachute.update(parachute: Model, car: Model, attachPoint: CFrame, openness: number)
	if openness <= 0 then
		if parachute.Parent then
			parachute.Parent = nil
		end
		return
	end
	parachute:ScaleTo(math.max(openness, MIN_SCALE))
	parachute:PivotTo(attachPoint)
	if not parachute.Parent then
		parachute.Parent = car
	end
end

return CarParachute

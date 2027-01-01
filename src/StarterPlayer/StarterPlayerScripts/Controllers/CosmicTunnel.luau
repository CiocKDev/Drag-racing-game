--!strict
-- Il tunnel di luce dietro il Portale Cosmico: pareti scure, anelli con i colori delle zone attraversate, strisce
-- e pianeti che vengono incontro all'auto. Ce n'è uno solo, attorno all'auto che si guarda.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LuckSceneConfig = require(ReplicatedStorage.Shared.LuckSceneConfig)
local TravelMotion = require(ReplicatedStorage.Shared.TravelMotion)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

local RADIUS = LuckSceneConfig.TUNNEL_RADIUS
local LENGTH = LuckSceneConfig.TUNNEL_LENGTH
local WALL_COUNT = LuckSceneConfig.TUNNEL_WALLS
-- Quanto il tunnel continua dietro l'auto, oltre la telecamera.
local BACK_STUDS = 90

local WALL_COLORS = { Color3.fromRGB(26, 10, 62), Color3.fromRGB(17, 7, 44) }
local STREAK_COLORS = { Color3.fromRGB(190, 90, 255), Color3.fromRGB(70, 230, 255) }
local STREAK_SIZE = Vector3.new(0.5, 0.3, 70) -- provvisorio
local RING_THICKNESS = 1.1 -- provvisorio

type Ring = { parts: { Part }, lap: number? }

local model: Model
local walls: { Part } = {}
local rings: { Ring } = {}
local streaks: { Part } = {}
local planets: { Part } = {}
local exitLight: Part

local CosmicTunnel = {}

local function createPart(size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Size = size
	part.Color = color
	part.Parent = model
	return part
end

-- Attorno all'asse del tunnel: 0 gradi è il fondo, il pezzo resta di piatto sulla parete.
local function getWallFrame(degrees: number, radius: number, z: number): CFrame
	return CFrame.Angles(0, 0, math.rad(degrees)) * CFrame.new(0, -radius, z)
end

-- roadPosition è l'asfalto sotto l'auto, distance i metri a cui è e share a che punto è il tunnel, da 0
-- a 1. Va chiamata a ogni fotogramma finché l'auto è dentro.
function CosmicTunnel.update(
	roadPosition: Vector3,
	distance: number,
	share: number,
	seconds: number,
	travelSeconds: number
)
	model.Parent = workspace
	local center =
		CFrame.new(roadPosition + Vector3.new(0, RADIUS + LuckSceneConfig.TUNNEL_LIFT_STUDS, 0))
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	local function place(part: Part, frame: CFrame)
		table.insert(parts, part)
		table.insert(frames, center * frame)
	end
	for index, wall in walls do
		place(wall, getWallFrame(360 * index / WALL_COUNT, RADIUS + 0.5, BACK_STUDS - LENGTH / 2))
	end
	for index, ring in rings do
		local z, lap = TravelMotion.getTunnelRing(index, seconds)
		if ring.lap ~= lap then
			ring.lap = lap
			local color = Color3.fromHex(ZoneConfig.getZoneAt(distance).look.lineHex)
			for _, part in ring.parts do
				part.Color = color
			end
		end
		for piece, part in ring.parts do
			place(part, getWallFrame(360 * piece / WALL_COUNT, RADIUS - RING_THICKNESS / 2, z))
		end
	end
	for index, streak in streaks do
		local degrees, z = TravelMotion.getTunnelStreak(index, seconds)
		place(streak, getWallFrame(degrees, RADIUS * 0.96, z))
	end
	for index, planet in planets do
		local degrees, radius, size, z = TravelMotion.getTunnelPlanet(index, seconds, travelSeconds)
		planet.Size = Vector3.one * RADIUS * size * 2
		place(planet, getWallFrame(degrees, RADIUS * radius, z))
	end
	-- L'uscita: un punto di luce che cresce.
	local exitSize = RADIUS * 2 * (0.1 + 0.9 * share ^ 3)
	exitLight.Size = Vector3.new(1, exitSize, exitSize)
	place(exitLight, CFrame.new(0, 0, BACK_STUDS - LENGTH + 5) * CFrame.Angles(0, math.rad(90), 0))
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

function CosmicTunnel.hide()
	model.Parent = nil
end

function CosmicTunnel.init()
	model = Instance.new("Model")
	model.Name = "CosmicTunnel"
	local wallWidth = 2 * (RADIUS + 1) * math.tan(math.pi / WALL_COUNT)
	for index = 1, WALL_COUNT do
		local size = Vector3.new(wallWidth, 1, LENGTH)
		walls[index] = createPart(size, WALL_COLORS[index % 2 + 1], Enum.Material.SmoothPlastic)
	end
	for index = 1, LuckSceneConfig.TUNNEL_RING_COUNT do
		local parts: { Part } = {}
		for place = 1, WALL_COUNT do
			local size = Vector3.new(wallWidth, RING_THICKNESS, RING_THICKNESS * 2)
			parts[place] = createPart(size, STREAK_COLORS[1], Enum.Material.Neon)
		end
		rings[index] = { parts = parts, lap = nil }
	end
	for index = 1, LuckSceneConfig.TUNNEL_STREAK_COUNT do
		streaks[index] = createPart(STREAK_SIZE, STREAK_COLORS[index % 2 + 1], Enum.Material.Neon)
	end
	for index = 1, LuckSceneConfig.TUNNEL_PLANET_COUNT do
		local zone = ZoneConfig.ZONES[(index * 2 - 1) % #ZoneConfig.ZONES + 1]
		local color = Color3.fromHex(zone.colorHex)
		local planet = createPart(Vector3.one, color, Enum.Material.SmoothPlastic)
		planet.Shape = Enum.PartType.Ball
		planets[index] = planet
	end
	exitLight = createPart(Vector3.one, Color3.fromRGB(240, 225, 255), Enum.Material.Neon)
	exitLight.Shape = Enum.PartType.Cylinder
end

return CosmicTunnel

--!strict
-- Effetti visivi della corsa che non appartengono a un'auto: colpi di telecamera, linee di velocità,
-- lampo dei sorpassi, cartello del record che esplode, fuochi d'artificio e monete di chi vince.
-- I pezzi si creano una volta sola e poi si riusano.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FeedbackConfig = require(ReplicatedStorage.Shared.FeedbackConfig)
local FeedbackMath = require(ReplicatedStorage.Shared.FeedbackMath)
local LuckMotion = require(ReplicatedStorage.Shared.LuckMotion)
local RaceConfig = require(ReplicatedStorage.Shared.RaceConfig)
local SpectacleMotion = require(ReplicatedStorage.Shared.SpectacleMotion)
local Types = require(ReplicatedStorage.Shared.Types)

local CONFETTI_COLORS = {
	Color3.fromRGB(255, 80, 90),
	Color3.fromRGB(255, 210, 60),
	Color3.fromRGB(80, 220, 110),
	Color3.fromRGB(70, 160, 255),
	Color3.fromRGB(220, 100, 255),
}
local WHITE = Color3.new(1, 1, 1)
-- Davanti alla telecamera, in alto: a questa velocità quelli lasciati sul cartello non si vedrebbero.
local CONFETTI_OFFSET = CFrame.new(0, 7, -24)

local LINE_THICKNESS = 0.14 -- provvisorio
local LINE_TRANSPARENCY = 0.45 -- provvisorio
-- Giri al secondo di ogni linea, da piano ad alta velocità.
local LINE_MIN_RATE = 1.2 -- provvisorio
local LINE_MAX_RATE = 3 -- provvisorio

-- Il lampo del sorpasso: una lama di luce sullo spartitraffico accanto all'auto.
local FLASH_COLOR = Color3.fromRGB(190, 240, 255)
local FLASH_LENGTH = 70 -- provvisorio
local FLASH_HEIGHT = 5 -- provvisorio
local FLASH_TRANSPARENCY = 0.15 -- provvisorio

local SHARD_COLORS = { Color3.fromRGB(35, 35, 40), Color3.fromRGB(255, 200, 40) }

local FIREWORK_AHEAD_STUDS = 80 -- provvisorio
local COIN_COLOR = Color3.fromRGB(255, 205, 50)
local COIN_DIAMETER = 1.5 -- provvisorio

-- Tutto ciò che questo modulo mette nel mondo.
local folder: Folder
local confettiPart: Part
local confettiEmitters: { ParticleEmitter } = {}
local speedLines: { Part } = {}
local shards: { Part } = {}
local coins: { Part } = {}
local overtakeFlash: Part
local fireworkEmitters: { ParticleEmitter } = {}
local fireworkPart: Part

local shakeSeconds = math.huge
local shakeDegrees = 0
local zoomDegrees = 0
-- L'asfalto sotto l'auto che si guarda e la sua velocità, in metri al secondo.
local viewPosition = Vector3.zero
local viewSpeed = 0
local lineTravel = 0
local shardSeconds = math.huge
local overtakeSeconds = math.huge
local overtakeSide = 1
local victorySeconds = math.huge
-- Quanti fuochi d'artificio sono già scoppiati.
local fireworkCount = 0

local VFXController = {}

local function getRandomAngle(maxDegrees: number): number
	return math.rad(maxDegrees * (2 * math.random() - 1))
end

local function kickCamera(kick: Types.ShiftKick)
	shakeSeconds = 0
	shakeDegrees = kick.shakeDegrees
	zoomDegrees = kick.zoomDegrees
end

-- Ciò che si nasconde esce dal mondo: non costa niente.
local function setShown(part: Part, isShown: boolean)
	if (part.Parent ~= nil) ~= isShown then
		part.Parent = if isShown then folder else nil
	end
end

function VFXController.playShift(quality: Types.ClickQuality)
	kickCamera(FeedbackConfig.SHIFT_KICKS[quality])
end

-- La visuale si allarga di colpo attraversando un portale.
function VFXController.playPortal()
	kickCamera(FeedbackConfig.PORTAL_KICK)
end

-- Il momento fortuna: più l'evento è raro, più forte è il colpo. Senza evento non c'è.
function VFXController.playLuck(eventId: string)
	local kick = LuckMotion.getScene(eventId).kick
	if kick then
		kickCamera(kick)
	end
end

-- L'auto trascinata dal razzo sbatte sull'asfalto.
function VFXController.playBounce()
	kickCamera(FeedbackConfig.BOUNCE_KICK)
end

-- Il lampo tra le corsie. side è -1 se chi si è superato sta a sinistra, 1 se a destra.
function VFXController.playOvertake(side: number)
	kickCamera(FeedbackConfig.OVERTAKE_KICK)
	overtakeSide = side
	overtakeSeconds = 0
end

-- Il cartello del record esplode in pezzi e coriandoli.
function VFXController.playConfetti()
	shardSeconds = 0
	for _, emitter in confettiEmitters do
		emitter:Emit(FeedbackConfig.CONFETTI_PER_COLOR)
	end
end

-- Fuochi d'artificio e pioggia di monete attorno all'auto, che deve essere ferma.
function VFXController.playVictory()
	victorySeconds = 0
	fireworkCount = 0
end

-- Va chiamata a ogni fotogramma prima di updateCamera.
function VFXController.setView(roadPosition: Vector3, speed: number)
	viewPosition = roadPosition
	viewSpeed = speed
end

local function updateSpeedLines(frameSeconds: number)
	local rush = FeedbackMath.getRush(viewSpeed)
	-- Chi ha chiesto a Roblox meno movimento non le vede.
	if GuiService.ReducedMotionEnabled then
		rush = 0
	end
	lineTravel += frameSeconds * (LINE_MIN_RATE + (LINE_MAX_RATE - LINE_MIN_RATE) * rush)
	for index, line in speedLines do
		local x, y, z, length = SpectacleMotion.getSpeedLine(index, lineTravel, rush)
		setShown(line, x ~= nil)
		if x then
			line.Size = Vector3.new(LINE_THICKNESS, LINE_THICKNESS, length)
			line.CFrame = CFrame.new(viewPosition + Vector3.new(x, y, z))
		end
	end
end

local function updateOvertakeFlash(frameSeconds: number)
	overtakeSeconds += frameSeconds
	local strength = 1 - math.min(overtakeSeconds / FeedbackConfig.OVERTAKE_FLASH_SECONDS, 1)
	-- Chi ha chiesto meno movimento non riceve lampi.
	local isShown = strength > 0 and not GuiService.ReducedMotionEnabled
	setShown(overtakeFlash, isShown)
	if isShown then
		local height = FLASH_HEIGHT * strength
		overtakeFlash.Size = Vector3.new(0.4, height, FLASH_LENGTH)
		overtakeFlash.Transparency = 1 - (1 - FLASH_TRANSPARENCY) * strength
		overtakeFlash.Position = viewPosition
			+ Vector3.new(
				overtakeSide * RaceConfig.LANE_WIDTH_STUDS / 2,
				1 + height / 2,
				-FLASH_LENGTH / 3
			)
	end
end

local function updateShards(frameSeconds: number)
	shardSeconds += frameSeconds
	local isShown = shardSeconds < SpectacleMotion.SHARD_SECONDS
	for index, shard in shards do
		setShown(shard, isShown)
		if isShown then
			local x, y, z, turn = SpectacleMotion.getShard(index, shardSeconds)
			shard.CFrame = confettiPart.CFrame
				* CFrame.new(x, y, z)
				* CFrame.Angles(turn, turn * 0.6, turn * 0.3)
		end
	end
end

local function updateVictory(frameSeconds: number)
	victorySeconds += frameSeconds
	for index, coin in coins do
		local x, y, z, turn = SpectacleMotion.getCoin(index, victorySeconds)
		setShown(coin, x ~= nil)
		if x then
			coin.CFrame = CFrame.new(viewPosition + Vector3.new(x, y, z))
				* CFrame.Angles(0, turn, 0.4)
		end
	end
	local nextFirework = FeedbackConfig.FIREWORKS[fireworkCount + 1]
	if
		victorySeconds < SpectacleMotion.VICTORY_SECONDS
		and nextFirework
		and victorySeconds >= nextFirework.seconds
	then
		fireworkCount += 1
		local emitter = fireworkEmitters[(fireworkCount - 1) % #fireworkEmitters + 1]
		local point = emitter.Parent :: Attachment
		fireworkPart.Position = viewPosition
		point.Position = Vector3.new(nextFirework.x, nextFirework.y, -FIREWORK_AHEAD_STUDS)
		emitter:Emit(FeedbackConfig.FIREWORK_SPARKS)
	end
end

-- Va chiamata a ogni fotogramma dopo CameraController, che rimette la telecamera al suo posto.
function VFXController.updateCamera(frameSeconds: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	confettiPart.CFrame = camera.CFrame * CONFETTI_OFFSET
	updateSpeedLines(frameSeconds)
	updateOvertakeFlash(frameSeconds)
	updateShards(frameSeconds)
	updateVictory(frameSeconds)
	shakeSeconds += frameSeconds
	local strength = FeedbackMath.getShakeStrength(shakeSeconds)
	-- Chi ha chiesto a Roblox meno movimento non riceve scossoni.
	if GuiService.ReducedMotionEnabled then
		strength = 0
	end
	camera.FieldOfView += zoomDegrees * strength
	if strength > 0 then
		local degrees = shakeDegrees * strength
		camera.CFrame *= CFrame.Angles(
			getRandomAngle(degrees),
			getRandomAngle(degrees),
			getRandomAngle(degrees)
		)
	end
end

function VFXController.reset()
	for _, emitters in { confettiEmitters, fireworkEmitters } do
		for _, emitter in emitters do
			emitter:Clear()
		end
	end
	for _, parts in { speedLines, shards, coins, { overtakeFlash } } do
		for _, part in parts do
			setShown(part, false)
		end
	end
	viewSpeed = 0
	shardSeconds = math.huge
	overtakeSeconds = math.huge
	victorySeconds = math.huge
	shakeSeconds = math.huge
	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = FeedbackConfig.FIELD_OF_VIEW_DEGREES
	end
end

local function createPart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = material
	return part
end

local function createConfetti()
	confettiPart = createPart("Confetti", Vector3.new(30, 4, 4), WHITE, Enum.Material.SmoothPlastic)
	confettiPart.Transparency = 1
	for _, color in CONFETTI_COLORS do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/SquareParticle.png"
		emitter.Color = ColorSequence.new(color)
		emitter.Enabled = false
		-- I coriandoli viaggiano con l'auto.
		emitter.LockedToPart = true
		emitter.Lifetime =
			NumberRange.new(FeedbackConfig.CONFETTI_SECONDS / 2, FeedbackConfig.CONFETTI_SECONDS)
		emitter.Speed = NumberRange.new(4, 14)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -14, 0)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-360, 360)
		emitter.Size = NumberSequence.new(0.5)
		emitter.LightInfluence = 0
		emitter.Parent = confettiPart
		table.insert(confettiEmitters, emitter)
	end
	confettiPart.Parent = folder
end

-- Un punto per colore: spostarlo non muove le scintille già scoppiate.
local function createFireworks()
	fireworkPart = createPart("Fireworks", Vector3.one, WHITE, Enum.Material.SmoothPlastic)
	fireworkPart.Transparency = 1
	for _, color in CONFETTI_COLORS do
		local point = Instance.new("Attachment")
		point.Parent = fireworkPart
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(WHITE, color)
		emitter.Enabled = false
		emitter.Lifetime = NumberRange.new(0.9, 1.5)
		-- Stessa velocità per tutte: lo scoppio è una sfera che si apre di colpo e poi scende.
		emitter.Speed = NumberRange.new(38, 46)
		emitter.Drag = 2.5
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, -9, 0)
		emitter.Size = NumberSequence.new(4, 0.5)
		emitter.Transparency = NumberSequence.new(0, 1)
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Parent = point
		table.insert(fireworkEmitters, emitter)
	end
	fireworkPart.Parent = folder
end

function VFXController.init()
	folder = Instance.new("Folder")
	folder.Name = "RaceEffects"
	folder.Parent = workspace
	createConfetti()
	createFireworks()
	for index = 1, SpectacleMotion.LINE_COUNT do
		local line = createPart("SpeedLine", Vector3.one, WHITE, Enum.Material.Neon)
		line.Transparency = LINE_TRANSPARENCY
		speedLines[index] = line
	end
	local shardSize = Vector3.new(SpectacleMotion.SHARD_STUDS, SpectacleMotion.SHARD_STUDS, 0.6)
	for index = 1, SpectacleMotion.SHARD_COUNT do
		local color = SHARD_COLORS[index % #SHARD_COLORS + 1]
		shards[index] = createPart("Shard", shardSize, color, Enum.Material.SmoothPlastic)
	end
	for index = 1, SpectacleMotion.COIN_COUNT do
		local coinSize = Vector3.new(0.25, COIN_DIAMETER, COIN_DIAMETER)
		local coin = createPart("Coin", coinSize, COIN_COLOR, Enum.Material.SmoothPlastic)
		coin.Shape = Enum.PartType.Cylinder
		coins[index] = coin
	end
	overtakeFlash = createPart("OvertakeFlash", Vector3.one, FLASH_COLOR, Enum.Material.Neon)
end

return VFXController

--!strict
-- Ciò che sta ai lati della strada: a ogni modulo di strada il suo modello di Assets/ZoneModules, preso
-- da quelli già usati se ce n'è uno libero. Muove anche gli elementi animati, solo vicino all'auto.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ModelMover = require(script.Parent.ModelMover)
local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local SceneryMotion = require(ReplicatedStorage.Shared.SceneryMotion)
local Texts = require(ReplicatedStorage.Shared.Texts)
local UIElements = require(script.Parent.UIElements)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

-- Più lontano i movimenti non si notano.
local ANIMATED_MODULES_AHEAD = 5
-- Dove aspettano i modelli liberi, lontano da tutto: toglierli dalla scena e rimetterli costa di più.
local PARKING = CFrame.new(0, 30000, 0)

export type AnimatedElement = {
	instance: PVInstance,
	motion: string,
	phase: number,
	-- Il suo posto rispetto all'inizio del modulo.
	offset: CFrame,
}

type Scenery = {
	moduleId: string,
	model: Model,
	mover: ModelMover.Mover,
	animatedElements: { AnimatedElement },
}

local folder: Folder
-- La chiave è il posto sulla strada, come in MapStreamer.
local shownSceneries: { [number]: Scenery } = {}
local freeSceneries: { [string]: { Scenery } } = {}
-- Quanti ne esistono di ogni tipo, in uso o liberi.
local createdCounts: { [string]: number } = {}
-- Modelli da preparare per la prossima zona.
local preloadQueue: { string } = {}
local currentIndex = 0

local ZoneScenery = {}

-- I pezzi di un modello con l'attributo Motion, con il loro posto rispetto al pivot.
function ZoneScenery.collectAnimated(model: Model): { AnimatedElement }
	local modulePivot = model:GetPivot()
	local animatedElements: { AnimatedElement } = {}
	for _, instance in model:GetDescendants() do
		local motion = instance:GetAttribute("Motion")
		if typeof(motion) == "string" and instance:IsA("PVInstance") then
			table.insert(animatedElements, {
				instance = instance,
				motion = motion,
				phase = instance:GetAttribute("MotionPhase") :: number? or 0,
				offset = modulePivot:ToObjectSpace(instance:GetPivot()),
			})
		end
	end
	return animatedElements
end

local function createScenery(moduleId: string): Scenery?
	local template = ReplicatedStorage.Assets.ZoneModules:FindFirstChild(moduleId)
	if not template or not template:IsA("Model") then
		warn(`Manca il modello {moduleId} in Assets/ZoneModules`)
		return nil
	end
	local model = template:Clone()
	local animatedElements = ZoneScenery.collectAnimated(model)
	for _, instance in model:GetDescendants() do
		local signText = instance:GetAttribute("SignText")
		if typeof(signText) == "string" and instance:IsA("BasePart") then
			-- Verso chi arriva.
			UIElements.createSign(instance, Enum.NormalId.Back, Texts.SCENERY_SIGNS[signText])
		end
	end
	createdCounts[moduleId] = (createdCounts[moduleId] or 0) + 1
	return {
		moduleId = moduleId,
		model = model,
		mover = ModelMover.create(model),
		animatedElements = animatedElements,
	}
end

function ZoneScenery.show(moduleIndex: number)
	local moduleId = ZoneConfig.getModuleId(moduleIndex)
	if not moduleId then
		return
	end
	local freeList = freeSceneries[moduleId]
	local scenery = freeList and table.remove(freeList) or createScenery(moduleId)
	if not scenery then
		return
	end
	local startMeter = moduleIndex * ZoneConfig.MODULE_LENGTH
	scenery.model.Parent = folder
	ModelMover.moveTo(scenery.mover, CFrame.new(0, 0, RaceMath.getRoadZ(startMeter)))
	shownSceneries[moduleIndex] = scenery
end

function ZoneScenery.hide(moduleIndex: number)
	local scenery = shownSceneries[moduleIndex]
	if not scenery then
		return
	end
	shownSceneries[moduleIndex] = nil
	ModelMover.moveTo(scenery.mover, PARKING)
	local freeList = freeSceneries[scenery.moduleId] or {}
	freeSceneries[scenery.moduleId] = freeList
	table.insert(freeList, scenery)
end

-- Prepara in anticipo i modelli dei primi moduleCount moduli di una zona: arrivando al portale ci sono già.
function ZoneScenery.preload(zoneIndex: number, moduleCount: number)
	table.clear(preloadQueue)
	for moduleId, count in ZoneConfig.getFirstModules(zoneIndex, moduleCount) do
		for _ = (createdCounts[moduleId] or 0) + 1, count do
			table.insert(preloadQueue, moduleId)
		end
	end
end

-- Uno per fotogramma: tutti insieme farebbero uno scatto.
local function preloadNext()
	local moduleId = table.remove(preloadQueue)
	local scenery = moduleId and createScenery(moduleId)
	if not moduleId or not scenery then
		return
	end
	local freeList = freeSceneries[moduleId] or {}
	freeSceneries[moduleId] = freeList
	table.insert(freeList, scenery)
	-- Scarica anche le mesh, che altrimenti arriverebbero solo quando il modello si vede.
	task.spawn(function()
		ContentProvider:PreloadAsync({ scenery.model })
	end)
end

-- Dove si trova l'auto, in metri: si anima solo ciò che le sta vicino.
function ZoneScenery.setDistance(distance: number)
	currentIndex = math.floor(distance / ZoneConfig.MODULE_LENGTH)
end

local function animateElement(element: AnimatedElement, modulePivot: CFrame, seconds: number)
	local instance = element.instance
	if element.motion == SceneryMotion.BLINK then
		if instance:IsA("BasePart") then
			local isLit = SceneryMotion.isLit(seconds, element.phase)
			instance.Material = if isLit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		return
	end
	local pose = SceneryMotion.getPose(element.motion, seconds, element.phase)
	ModelMover.pivotTo(
		instance,
		modulePivot
			* element.offset
			* CFrame.new(pose.x, pose.y, 0)
			* CFrame.Angles(0, math.rad(pose.turnDegrees), math.rad(pose.tiltDegrees))
	)
end

function ZoneScenery.animateElements(elements: { AnimatedElement }, pivot: CFrame, seconds: number)
	for _, element in elements do
		animateElement(element, pivot, seconds)
	end
end

local function animate()
	local seconds = os.clock()
	for moduleIndex = currentIndex, currentIndex + ANIMATED_MODULES_AHEAD do
		local scenery = shownSceneries[moduleIndex]
		if scenery then
			local modulePivot = scenery.model:GetPivot()
			ZoneScenery.animateElements(scenery.animatedElements, modulePivot, seconds)
		end
	end
end

function ZoneScenery.init()
	folder = Instance.new("Folder")
	folder.Name = "Scenery"
	folder.Parent = workspace
end

function ZoneScenery.start()
	RunService.PreRender:Connect(animate)
	RunService.Heartbeat:Connect(preloadNext)
end

return ZoneScenery

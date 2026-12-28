--!strict
-- Passaggio tra lobby e corsa: in lobby il personaggio cammina, in corsa sta fermo nell'area nascosta.
-- Per correre si attraversa un arco. L'aspetto della lobby sta in Workspace/Lobby.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraController = require(script.Parent.CameraController)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)

-- Altezza del personaggio sopra il pavimento quando ci viene messo.
local CHARACTER_HEIGHT = 4
-- Attraversando l'arco lo toccano molte parti del corpo: conta una volta sola.
local ARCH_COOLDOWN_SECONDS = 2

type Arch = {
	-- Anche l'inizio del nome dei suoi blocchi in Plaza.
	mode: Types.RaceMode,
	isOpen: boolean,
}

-- 1v1 e Multiplayer aprono con la fase 3.
local ARCHES: { Arch } = {
	{ mode = "Solo", isOpen = true },
	{ mode = "Duel", isOpen = false },
	{ mode = "Multiplayer", isOpen = false },
}

local isInLobby = true
local playHandler: ((mode: Types.RaceMode) -> ())? = nil
local lastArchAt = 0

local LobbyController = {}

-- Mette il personaggio dove deve stare adesso. Aspetta, se sta ancora comparendo.
local function placeCharacter(character: Model)
	local rootPart = character:WaitForChild("HumanoidRootPart", 10)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not rootPart or not rootPart:IsA("BasePart") or not humanoid then
		warn("Personaggio incompleto: non è stato spostato")
		return
	end
	local lobby = workspace:WaitForChild("Lobby")
	local place = if isInLobby
		then lobby:WaitForChild("Plaza"):WaitForChild("Spawn")
		else lobby:WaitForChild("HiddenArea")
	character:PivotTo((place :: BasePart).CFrame + Vector3.new(0, CHARACTER_HEIGHT, 0))
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.Anchored = not isInLobby
	if isInLobby then
		CameraController.followCharacter(humanoid :: Humanoid)
	end
end

local function setInLobby(isNowInLobby: boolean)
	isInLobby = isNowInLobby
	-- In corsa, su telefono, levetta e pulsante di salto ruberebbero i tocchi.
	GuiService.TouchControlsEnabled = isNowInLobby
	local character = Players.LocalPlayer.Character
	if character then
		task.spawn(placeCharacter, character)
	end
end

function LobbyController.enter()
	UIController.showLobby()
	setInLobby(true)
end

function LobbyController.leave()
	setInLobby(false)
end

function LobbyController.setPlayHandler(onPlay: (mode: Types.RaceMode) -> ())
	playHandler = onPlay
end

local function onArchTouched(arch: Arch, part: BasePart)
	local character = Players.LocalPlayer.Character
	if not isInLobby or not character or not part:IsDescendantOf(character) then
		return
	end
	if os.clock() - lastArchAt <= ARCH_COOLDOWN_SECONDS then
		return
	end
	lastArchAt = os.clock()
	if not arch.isOpen then
		UIController.showLobbyMessage(Texts.formatComingSoon(Texts.MODE_NAMES[arch.mode]))
	elseif playHandler then
		playHandler(arch.mode)
	end
end

local function setupArch(plaza: Instance, arch: Arch)
	UIElements.createSign(
		plaza:WaitForChild(`{arch.mode}Board`) :: BasePart,
		Enum.NormalId.Back,
		Texts.MODE_NAMES[arch.mode],
		if arch.isOpen then nil else Texts.COMING_SOON
	)
	local trigger = plaza:WaitForChild(`{arch.mode}Trigger`) :: BasePart
	trigger.Touched:Connect(function(part: BasePart)
		onArchTouched(arch, part)
	end)
end

function LobbyController.start()
	Players.LocalPlayer.CharacterAdded:Connect(placeCharacter)
	local lobby = workspace:WaitForChild("Lobby")
	local plaza = lobby:WaitForChild("Plaza")
	for _, arch in ARCHES do
		setupArch(plaza, arch)
	end
	UIElements.createSign(
		lobby:WaitForChild("Garage"):WaitForChild("Board") :: BasePart,
		Enum.NormalId.Left,
		Texts.GARAGE
	)
end

return LobbyController

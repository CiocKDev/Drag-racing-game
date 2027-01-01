--!strict
-- Il viale dei nomi: dove la strada si dissolve, un cartello sospeso per modulo con chi, tra i presenti
-- nel server, è arrivato fin lì. Lo decide il server, con l'attributo HasReachedEnd di ogni giocatore.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RaceMath = require(ReplicatedStorage.Shared.RaceMath)
local Texts = require(ReplicatedStorage.Shared.Texts)
local UIElements = require(script.Parent.UIElements)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

local REACHED_ATTRIBUTE = "HasReachedEnd"

-- In studs. Sotto i 40 di altezza passano auto e telecamera.
local BOARD_WIDTH = 84
local BOARD_HEIGHT = 22
local BOARD_BOTTOM = 43
local FRAME_THICKNESS = 1.6
-- Le scritte non superano i 100 punti: così un nome solo è alto fino a 10 studs.
local PIXELS_PER_STUD = 10
local VISIBLE_STUDS = 1500

type Board = {
	meter: number,
	model: Model,
	namesLabel: TextLabel,
}

local folder: Folder
local boards: { Board } = {}

local ArrivalBoards = {}

local function createPart(parent: Instance, size: Vector3, cframe: CFrame, color: Color3): Part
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
	part.Parent = parent
	return part
end

local function createBoard(meter: number): Board
	local model = Instance.new("Model")
	model.Name = "ArrivalBoard"
	local center = CFrame.new(0, BOARD_BOTTOM + BOARD_HEIGHT / 2, RaceMath.getRoadZ(meter))
	local lineColor = Color3.fromHex(ZoneConfig.getLineHex(meter / ZoneConfig.MODULE_LENGTH))
	local panel =
		createPart(model, Vector3.new(BOARD_WIDTH, BOARD_HEIGHT, 1), center, UIElements.COLORS.Base)
	for _, side in { -1, 1 } do
		local offset = CFrame.new(0, side * (BOARD_HEIGHT + FRAME_THICKNESS) / 2, 0)
		local size = Vector3.new(BOARD_WIDTH, FRAME_THICKNESS, 2)
		createPart(model, size, center * offset, lineColor).Material = Enum.Material.Neon
	end
	-- Verso chi arriva.
	local gui =
		UIElements.createSign(panel, Enum.NormalId.Back, Texts.ARRIVALS_TITLE, Texts.ARRIVALS_EMPTY)
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.MaxDistance = VISIBLE_STUDS
	local title = gui:FindFirstChild("Text") :: TextLabel
	title.Size = UDim2.fromScale(0.96, 0.27)
	title.TextColor3 = lineColor
	local namesLabel = gui:FindFirstChild("Subtitle") :: TextLabel
	namesLabel.Position = UDim2.fromScale(0.5, 0.36)
	namesLabel.Size = UDim2.fromScale(0.94, 0.58)
	namesLabel.TextWrapped = true
	return { meter = meter, model = model, namesLabel = namesLabel }
end

local function updateNames()
	local names: { string } = {}
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(REACHED_ATTRIBUTE) == true then
			table.insert(names, player.DisplayName)
		end
	end
	table.sort(names)
	local text = Texts.formatArrivals(names)
	for _, board in boards do
		board.namesLabel.Text = text
	end
end

local function onPlayerAdded(player: Player)
	player:GetAttributeChangedSignal(REACHED_ATTRIBUTE):Connect(updateNames)
	updateNames()
end

-- Va chiamata a ogni fotogramma: mostra i cartelli tra firstMeter e lastMeter, il tratto costruito.
function ArrivalBoards.update(firstMeter: number, lastMeter: number)
	for _, board in boards do
		local isShown = board.meter >= firstMeter and board.meter <= lastMeter
		if isShown ~= (board.model.Parent ~= nil) then
			board.model.Parent = if isShown then folder else nil
		end
	end
end

function ArrivalBoards.init()
	folder = Instance.new("Folder")
	folder.Name = "ArrivalBoards"
	folder.Parent = workspace
	local step = ZoneConfig.MODULE_LENGTH
	for meter = ZoneConfig.DISSOLVE_START_METER, ZoneConfig.LAST_STOP_METER, step do
		table.insert(boards, createBoard(meter))
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	-- Chi esce è ancora nell'elenco finché l'evento non è finito.
	Players.PlayerRemoving:Connect(function()
		task.defer(updateNames)
	end)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return ArrivalBoards

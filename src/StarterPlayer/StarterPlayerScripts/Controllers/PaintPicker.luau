--!strict
-- La scelta della vernice, dentro il pannello del garage: una casella per vernice, con i suoi due
-- colori, più il colore originale. Quelle da sbloccare sono scure e con il lucchetto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIElements = require(script.Parent.UIElements)

local COLORS = UIElements.COLORS
local LOCKED_COLOR = COLORS.Line
-- Quanto è scura una vernice da sbloccare: se ne intuisce il colore.
local LOCKED_DARKNESS = 0.65

local COLUMN_COUNT = 4
local GRID_TOP = 0.23
local GRID_HEIGHT = 0.63
-- Parte di ogni cella occupata dalla casella.
local TILE_SHARE = 0.88

type Tile = {
	-- Vuoto per il colore originale.
	paintId: string,
	button: TextButton,
	accent: Frame,
	lock: TextLabel,
	border: UIStroke,
}

export type Picker = {
	frame: Frame,
	-- La casella da selezionare con il controller.
	firstButton: TextButton,
	refresh: (car: Types.CarData, data: Types.PlayerData) -> (),
}

local PaintPicker = {}

local function createTile(
	parent: Frame,
	index: number,
	rowCount: number,
	paintId: string,
	onPick: (paintId: string) -> ()
): Tile
	local column, row = (index - 1) % COLUMN_COUNT, (index - 1) // COLUMN_COUNT
	local cellWidth, cellHeight = 0.94 / COLUMN_COUNT, GRID_HEIGHT / rowCount
	local button = UIElements.createButton(
		parent,
		if paintId == "" then "Original" else paintId,
		UDim2.fromScale(0.03 + (column + 0.5) * cellWidth, GRID_TOP + row * cellHeight),
		UDim2.fromScale(cellWidth * TILE_SHARE, cellHeight * TILE_SHARE),
		LOCKED_COLOR,
		"",
		"Swatch"
	)
	button.Activated:Connect(function()
		onPick(paintId)
	end)

	local accent = Instance.new("Frame")
	accent.Name = "Accent"
	accent.Position = UDim2.fromScale(0.08, 0.1)
	accent.Size = UDim2.fromScale(0.84, 0.16)
	accent.Parent = button
	UIElements.addCorner(accent, 0.5)

	UIElements.createLabel(
		button,
		"PaintName",
		UDim2.fromScale(0.5, 0.6),
		UDim2.fromScale(0.94, 0.36),
		"Note"
	).Text =
		Texts.getPaintName(paintId)
	local lock = UIElements.createLabel(
		button,
		"Lock",
		UDim2.fromScale(0.5, 0.28),
		UDim2.fromScale(0.5, 0.32)
	)
	lock.Text = "🔒"

	local border = button:FindFirstChild("Border") :: UIStroke
	return { paintId = paintId, button = button, accent = accent, lock = lock, border = border }
end

-- onPick riceve anche le vernici da sbloccare: chi lo chiama spiega come ottenerle.
function PaintPicker.create(parent: Instance, onPick: (paintId: string) -> ()): Picker
	local frame = Instance.new("Frame")
	frame.Name = "Paints"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = parent
	local hintLabel = UIElements.createLabel(
		frame,
		"Hint",
		UDim2.fromScale(0.44, 0.13),
		UDim2.fromScale(0.78, 0.08),
		"Note"
	)
	hintLabel.TextXAlignment = Enum.TextXAlignment.Left
	hintLabel.Text = Texts.PAINT_HINT

	local rowCount = math.ceil((#SouvenirConfig.PAINTS + 1) / COLUMN_COUNT)
	local originalTile = createTile(frame, 1, rowCount, "", onPick)
	local tiles = { originalTile }
	for index, paint in SouvenirConfig.PAINTS do
		table.insert(tiles, createTile(frame, index + 1, rowCount, paint.id, onPick))
	end

	local function refresh(car: Types.CarData, data: Types.PlayerData)
		local selectedPaintId = PlayerData.getSelectedPaint(data)
		for _, tile in tiles do
			local paint = SouvenirConfig.getPaint(tile.paintId)
			local isUnlocked = paint == nil or PlayerData.ownsPaint(data, paint.id)
			local bodyColor = Color3.fromHex(if paint then paint.bodyHex else car.colorHex)
			local accentColor =
				Color3.fromHex(if paint then paint.accentHex else car.blocks.accentHex)
			local darkness = if isUnlocked then 0 else LOCKED_DARKNESS
			tile.button.BackgroundColor3 = bodyColor:Lerp(LOCKED_COLOR, darkness)
			tile.accent.BackgroundColor3 = accentColor:Lerp(LOCKED_COLOR, darkness)
			tile.lock.Visible = not isUnlocked
			tile.border.Color = if tile.paintId == selectedPaintId then COLORS.Go else COLORS.Line
		end
	end
	return { frame = frame, firstButton = originalTile.button, refresh = refresh }
end

return PaintPicker

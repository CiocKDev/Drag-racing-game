--!strict
-- L'Album: una pagina per zona con i suoi souvenir; quelli mancanti sono sagome scure. Si apre dal
-- pulsante della lobby e si chiude da solo quando parte una corsa.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local SouvenirTile = require(script.Parent.SouvenirTile)
local Texts = require(ReplicatedStorage.Shared.Texts)
local Types = require(ReplicatedStorage.Shared.Types)
local UIController = require(script.Parent.UIController)
local UIElements = require(script.Parent.UIElements)
local ZoneConfig = require(ReplicatedStorage.Shared.ZoneConfig)

local COLORS = UIElements.COLORS

type Slot = {
	tile: SouvenirTile.Tile,
	nameLabel: TextLabel,
	versionsLabel: TextLabel,
}

local panel: Frame
local totalLabel: TextLabel
local zoneHeader: Frame
local zoneLabel: TextLabel
local zoneCountLabel: TextLabel
local nextButton: TextButton
local slots: { Slot } = {}
local pageIndex = 1
-- Finché non arrivano i dati del server, quelli di chi non ha ancora corso.
local playerData: Types.PlayerData = PlayerData.new()

local AlbumController = {}

local function showSlot(slot: Slot, souvenir: Types.SouvenirData)
	local versions = playerData.souvenirs[souvenir.id] or {}
	local bestVersion = SouvenirConfig.getBestVersion(versions)
	SouvenirTile.show(slot.tile, souvenir.id, bestVersion)
	slot.nameLabel.Text = if bestVersion
		then Texts.SOUVENIR_NAMES[souvenir.id]
		else Texts.SOUVENIR_MISSING
	slot.nameLabel.TextColor3 = if bestVersion then COLORS.Text else COLORS.Muted
	slot.versionsLabel.Text = Texts.formatSouvenirVersions(versions)
end

local function refresh()
	local foundCount, totalCount = 0, 0
	for zoneId, souvenirs in SouvenirConfig.SOUVENIRS do
		foundCount += SouvenirConfig.countFound(zoneId, playerData.souvenirs)
		totalCount += #souvenirs
	end
	totalLabel.Text = Texts.formatAlbumTitle(foundCount, totalCount)

	local zone = ZoneConfig.ZONES[pageIndex]
	local zoneSouvenirs = SouvenirConfig.SOUVENIRS[zone.id]
	zoneHeader.BackgroundColor3 = Color3.fromHex(zone.colorHex)
	zoneLabel.Text = Texts.getZoneName(zone.id, PlayerData.isZoneHidden(playerData, zone.id))
	local zoneFoundCount = SouvenirConfig.countFound(zone.id, playerData.souvenirs)
	local paint = SouvenirConfig.getZonePaint(zone.id)
	zoneCountLabel.Text = if paint
		then Texts.formatPageProgress(
			zoneFoundCount,
			#zoneSouvenirs,
			paint.id,
			PlayerData.ownsPaint(playerData, paint.id)
		)
		else Texts.formatFoundCount(zoneFoundCount, #zoneSouvenirs)
	for index, slot in slots do
		local souvenir = zoneSouvenirs[index]
		slot.tile.frame.Visible = souvenir ~= nil
		slot.nameLabel.Visible = souvenir ~= nil
		slot.versionsLabel.Visible = souvenir ~= nil
		if souvenir then
			showSlot(slot, souvenir)
		end
	end
end

-- Dopo l'ultima pagina torna la prima, e viceversa.
local function turnPage(step: number)
	pageIndex = (pageIndex - 1 + step) % #ZoneConfig.ZONES + 1
	refresh()
end

local function close()
	panel.Visible = false
end

local function toggle()
	if panel.Visible then
		close()
		return
	end
	refresh()
	panel.Visible = true
	-- Con il controller un pulsante si preme solo se è selezionato.
	if UserInputService:GetLastInputType().Name:match("^Gamepad") then
		GuiService.SelectedObject = nextButton
	end
end

local function createSlots()
	local slotCount = 0
	for _, souvenirs in SouvenirConfig.SOUVENIRS do
		slotCount = math.max(slotCount, #souvenirs)
	end
	for index = 1, slotCount do
		local centerX = (index - 0.5) / slotCount
		local width = 0.84 / slotCount
		slots[index] = {
			tile = SouvenirTile.create(
				panel,
				`Souvenir{index}`,
				UDim2.fromScale(centerX, 0.4),
				UDim2.fromScale(width, 0.32)
			),
			nameLabel = UIElements.createLabel(
				panel,
				`Name{index}`,
				UDim2.fromScale(centerX, 0.73),
				UDim2.fromScale(width, 0.13),
				"Note"
			),
			versionsLabel = UIElements.createLabel(
				panel,
				`Versions{index}`,
				UDim2.fromScale(centerX, 0.87),
				UDim2.fromScale(width, 0.09),
				"Note"
			),
		}
	end
end

local function createPageButton(
	name: string,
	text: string,
	centerX: number,
	step: number
): TextButton
	local button = UIElements.createButton(
		panel,
		name,
		UDim2.fromScale(centerX, 0.15),
		UDim2.fromScale(0.1, 0.12),
		COLORS.Album,
		text
	)
	button.Activated:Connect(function()
		turnPage(step)
	end)
	return button
end

local function createPanel(parent: Frame)
	panel, totalLabel = UIElements.createSidePanel(parent, "AlbumPanel", 0.52, COLORS.Album)

	zoneHeader = Instance.new("Frame")
	zoneHeader.Name = "ZoneHeader"
	zoneHeader.AnchorPoint = Vector2.new(0.5, 0)
	zoneHeader.Position = UDim2.fromScale(0.5, 0.15)
	zoneHeader.Size = UDim2.fromScale(0.7, 0.12)
	zoneHeader.Parent = panel
	UIElements.addRoundCorner(zoneHeader)
	UIElements.addBorder(zoneHeader, COLORS.Line)
	zoneLabel = UIElements.createLabel(
		zoneHeader,
		"Zone",
		UDim2.fromScale(0.5, 0.1),
		UDim2.fromScale(0.94, 0.8),
		"Title"
	)
	zoneCountLabel = UIElements.createLabel(
		panel,
		"ZoneCount",
		UDim2.fromScale(0.5, 0.29),
		UDim2.fromScale(0.94, 0.08),
		"Note"
	)
	createPageButton("Previous", "<", 0.08, -1)
	nextButton = createPageButton("Next", ">", 0.92, 1)
	createSlots()
end

function AlbumController.start()
	local lobbyView = UIController.getLobbyView()
	createPanel(lobbyView)
	UIController.addExclusivePanel(panel, "Album")
	lobbyView:GetPropertyChangedSignal("Visible"):Connect(close)
	UIController.addDataHandler(function(data: Types.PlayerData)
		playerData = data
		refresh()
	end)
	UIController.setMenuHandler("Album", toggle)
end

return AlbumController

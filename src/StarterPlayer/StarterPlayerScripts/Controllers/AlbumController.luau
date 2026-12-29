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

local PANEL_COLOR = Color3.fromRGB(27, 26, 51)
local CLOSE_COLOR = Color3.fromRGB(225, 60, 70)
local PAGE_BUTTON_COLOR = Color3.fromRGB(70, 110, 230)
local MISSING_TEXT_COLOR = Color3.fromRGB(165, 165, 180)
local FOUND_TEXT_COLOR = Color3.fromRGB(255, 255, 255)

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
	SouvenirTile.show(slot.tile, souvenir.icon, bestVersion)
	slot.nameLabel.Text = if bestVersion
		then Texts.SOUVENIR_NAMES[souvenir.id]
		else Texts.SOUVENIR_MISSING
	slot.nameLabel.TextColor3 = if bestVersion then FOUND_TEXT_COLOR else MISSING_TEXT_COLOR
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
	if panel.Visible then
		panel.Visible = false
		GuiService.SelectedObject = nil
	end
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
				UDim2.fromScale(width, 0.34)
			),
			nameLabel = UIElements.createLabel(
				panel,
				`Name{index}`,
				UDim2.fromScale(centerX, 0.77),
				UDim2.fromScale(width, 0.09)
			),
			versionsLabel = UIElements.createLabel(
				panel,
				`Versions{index}`,
				UDim2.fromScale(centerX, 0.87),
				UDim2.fromScale(width, 0.06)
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
		PAGE_BUTTON_COLOR,
		text
	)
	button.Activated:Connect(function()
		turnPage(step)
	end)
	return button
end

local function createPanel(parent: Frame)
	panel = Instance.new("Frame")
	panel.Name = "AlbumPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.55, 0.53)
	panel.Size = UDim2.fromScale(0.72, 0.8)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.05
	-- Toccando il pannello non si deve cliccare ciò che c'è dietro.
	panel.Active = true
	panel.Visible = false
	panel.Parent = parent
	UIElements.addCorner(panel, 0.05)

	totalLabel = UIElements.createLabel(
		panel,
		"Total",
		UDim2.fromScale(0.5, 0.025),
		UDim2.fromScale(0.7, 0.1)
	)
	local closeButton = UIElements.createButton(
		panel,
		"Close",
		UDim2.fromScale(0.94, 0.02),
		UDim2.fromScale(0.07, 0.1),
		CLOSE_COLOR,
		"X"
	)
	closeButton.Activated:Connect(close)

	zoneHeader = Instance.new("Frame")
	zoneHeader.Name = "ZoneHeader"
	zoneHeader.AnchorPoint = Vector2.new(0.5, 0)
	zoneHeader.Position = UDim2.fromScale(0.5, 0.15)
	zoneHeader.Size = UDim2.fromScale(0.7, 0.12)
	zoneHeader.Parent = panel
	UIElements.addCorner(zoneHeader, 0.25)
	zoneLabel = UIElements.createLabel(
		zoneHeader,
		"Zone",
		UDim2.fromScale(0.5, 0.1),
		UDim2.fromScale(0.94, 0.8)
	)
	zoneCountLabel = UIElements.createLabel(
		panel,
		"ZoneCount",
		UDim2.fromScale(0.5, 0.29),
		UDim2.fromScale(0.9, 0.07)
	)
	createPageButton("Previous", "<", 0.08, -1)
	nextButton = createPageButton("Next", ">", 0.92, 1)
	createSlots()
end

function AlbumController.start()
	local lobbyView = UIController.getLobbyView()
	createPanel(lobbyView)
	UIController.addExclusivePanel(panel)
	lobbyView:GetPropertyChangedSignal("Visible"):Connect(close)
	UIController.addDataHandler(function(data: Types.PlayerData)
		playerData = data
		refresh()
	end)
	UIController.setAlbumHandler(toggle)
end

return AlbumController

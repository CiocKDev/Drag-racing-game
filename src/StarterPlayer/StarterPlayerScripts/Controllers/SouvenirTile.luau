--!strict
-- La casella di un souvenir, uguale a fine corsa e nell'Album: il colore dello sfondo dice la versione.
-- Mostra il modello di Assets/Souvenirs, oppure l'emoji di SouvenirConfig se non c'è ancora.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SouvenirConfig = require(ReplicatedStorage.Shared.SouvenirConfig)
local Types = require(ReplicatedStorage.Shared.Types)
local UIElements = require(script.Parent.UIElements)

local MISSING_COLOR = Color3.fromRGB(75, 75, 105)
-- Le icone sono emoji, che ignorano TextColor3 e GroupColor3: a farne sagome è un gradiente nero.
local SILHOUETTE = ColorSequence.new(Color3.fromRGB(0, 0, 0))
local VERSION_COLORS: { [string]: Color3 } = {
	Normal = Color3.fromRGB(150, 175, 225),
	Gold = Color3.fromRGB(255, 200, 40),
	Rainbow = Color3.fromRGB(255, 255, 255),
}
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 95, 95)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 215, 70)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(90, 230, 110)),
	ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 180, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(215, 105, 255)),
})

-- Da davanti, un po' di lato e dall'alto. I modelli guardano verso -Z e hanno il centro sull'origine.
local VIEW_DIRECTION = Vector3.new(0.55, 0.4, -1).Unit
local VIEW_FIELD_DEGREES = 30
local VIEW_DISTANCE = 9.5

export type Tile = {
	frame: Frame,
	icon: TextLabel,
	view: ViewportFrame,
	shownId: string?,
	rainbow: UIGradient,
	silhouette: UIGradient,
}

local SouvenirTile = {}

-- La posizione è il centro in alto. La casella è il quadrato più grande che sta in size.
function SouvenirTile.create(parent: Instance, name: string, position: UDim2, size: UDim2): Tile
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = position
	frame.Size = size
	frame.Parent = parent
	UIElements.addCorner(frame, 0.15)

	local constraint = Instance.new("UIAspectRatioConstraint")
	constraint.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Parent = frame

	local rainbow = Instance.new("UIGradient")
	rainbow.Color = RAINBOW
	rainbow.Rotation = 45
	rainbow.Parent = frame

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	icon.Size = UDim2.fromScale(0.8, 0.8)
	icon.BackgroundTransparency = 1
	icon.TextScaled = true
	-- Senza, le emoji si fermano a 100 punti e sugli schermi grandi restano piccole.
	icon.RichText = true
	icon.Parent = frame

	local silhouette = Instance.new("UIGradient")
	silhouette.Color = SILHOUETTE
	silhouette.Parent = icon

	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.Size = UDim2.fromScale(1, 1)
	view.BackgroundTransparency = 1
	view.Ambient = Color3.fromRGB(190, 190, 205)
	view.LightColor = Color3.fromRGB(255, 255, 255)
	view.LightDirection = Vector3.new(-0.4, -1, 0.8)
	view.Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView = VIEW_FIELD_DEGREES
	camera.CFrame = CFrame.lookAt(VIEW_DIRECTION * VIEW_DISTANCE, Vector3.zero)
	camera.Parent = view
	view.CurrentCamera = camera
	return {
		frame = frame,
		icon = icon,
		view = view,
		shownId = nil,
		rainbow = rainbow,
		silhouette = silhouette,
	}
end

-- version è nil se il souvenir manca: se ne vede solo la sagoma.
function SouvenirTile.show(tile: Tile, souvenirId: string, version: Types.SouvenirVersion?)
	if tile.shownId ~= souvenirId then
		tile.shownId = souvenirId
		local oldModel = tile.view:FindFirstChildOfClass("Model")
		if oldModel then
			oldModel:Destroy()
		end
		local template = ReplicatedStorage.Assets.Souvenirs:FindFirstChild(souvenirId)
		if template then
			template:Clone().Parent = tile.view
		end
		tile.view.Visible = template ~= nil
		tile.icon.Visible = template == nil
		tile.icon.Text = SouvenirConfig.getIcon(souvenirId)
	end
	-- Nero: resta solo la sagoma.
	tile.view.ImageColor3 = if version then Color3.new(1, 1, 1) else Color3.new()
	tile.silhouette.Enabled = version == nil
	tile.frame.BackgroundColor3 = if version then VERSION_COLORS[version] else MISSING_COLOR
	tile.rainbow.Enabled = version == "Rainbow"
end

return SouvenirTile

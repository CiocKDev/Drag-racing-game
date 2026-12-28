--!strict
-- L'unico comando del gioco: segnala quando viene premuto e lasciato, con l'istante esatto.
-- Vale lo stesso con Spazio, click sinistro, tocco, A o R2.

local UserInputService = game:GetService("UserInputService")

type InputHandler = (inputAt: number) -> ()

local COMMAND_INPUT_TYPES: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.Touch] = true,
}
local COMMAND_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.ButtonA] = true,
	[Enum.KeyCode.ButtonR2] = true,
}

-- Il tasto o il dito che sta premendo: finché non si alza, gli altri non contano.
local heldInput: InputObject? = nil
local pressHandler: InputHandler? = nil
local releaseHandler: InputHandler? = nil

local InputController = {}

local function onInputBegan(input: InputObject, isHandledByInterface: boolean)
	local isCommand = COMMAND_INPUT_TYPES[input.UserInputType] or COMMAND_KEYS[input.KeyCode]
	if isHandledByInterface or not isCommand or heldInput then
		return
	end
	heldInput = input
	if pressHandler then
		pressHandler(workspace:GetServerTimeNow())
	end
end

local function releaseHeldInput()
	if not heldInput then
		return
	end
	heldInput = nil
	if releaseHandler then
		releaseHandler(workspace:GetServerTimeNow())
	end
end

local function isHeldInput(input: InputObject): boolean
	if not heldInput or input == heldInput then
		return heldInput ~= nil
	end
	-- Ogni dito ha il suo InputObject; per tasti e mouse invece contano tipo e codice.
	return input.UserInputType ~= Enum.UserInputType.Touch
		and input.UserInputType == heldInput.UserInputType
		and input.KeyCode == heldInput.KeyCode
end

local function onInputEnded(input: InputObject)
	-- Il rilascio conta anche sopra un pulsante: altrimenti il tasto resterebbe premuto.
	if isHeldInput(input) then
		releaseHeldInput()
	end
end

-- Chi riceve pressione e rilascio; nil per non ascoltarli più.
function InputController.setHandlers(onPressed: InputHandler?, onReleased: InputHandler?)
	pressHandler = onPressed
	releaseHandler = onReleased
end

function InputController.init()
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	-- Fuori dalla finestra il rilascio può non arrivare: il comando resterebbe bloccato.
	UserInputService.WindowFocusReleased:Connect(releaseHeldInput)
end

return InputController

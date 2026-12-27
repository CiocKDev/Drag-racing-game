--!strict
-- L'unico comando del gioco: segnala quando viene premuto e lasciato, con l'istante esatto.

local UserInputService = game:GetService("UserInputService")

type InputHandler = (inputAt: number) -> ()

local pressHandler: InputHandler? = nil
local releaseHandler: InputHandler? = nil

local InputController = {}

local function onInputBegan(input: InputObject, isHandledByInterface: boolean)
	if isHandledByInterface or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if pressHandler then
		pressHandler(workspace:GetServerTimeNow())
	end
end

local function onInputEnded(input: InputObject)
	-- Il rilascio conta anche sopra un pulsante: altrimenti il tasto resterebbe premuto.
	if input.UserInputType == Enum.UserInputType.MouseButton1 and releaseHandler then
		releaseHandler(workspace:GetServerTimeNow())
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
end

return InputController

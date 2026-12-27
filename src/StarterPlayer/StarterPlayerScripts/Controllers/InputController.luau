--!strict
-- L'unico comando del gioco: segnala un click e l'istante esatto in cui è avvenuto.

local UserInputService = game:GetService("UserInputService")

type ClickHandler = (clickedAt: number) -> ()

local clickHandler: ClickHandler? = nil

local InputController = {}

local function onInputBegan(input: InputObject, isHandledByInterface: boolean)
	if isHandledByInterface or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	if clickHandler then
		clickHandler(workspace:GetServerTimeNow())
	end
end

-- Chi riceve i click; nil per non ascoltarli più.
function InputController.setClickHandler(handler: ClickHandler?)
	clickHandler = handler
end

function InputController.init()
	UserInputService.InputBegan:Connect(onInputBegan)
end

return InputController

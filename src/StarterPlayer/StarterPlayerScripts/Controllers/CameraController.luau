--!strict
-- Telecamera: in corsa dietro l'auto e in alto, in lobby quella normale di Roblox.

local CAMERA_OFFSET = Vector3.new(0, 11, 24)
local LOOK_OFFSET = Vector3.new(0, 2, -20)

local CameraController = {}

-- roadPosition è il punto dell'asfalto sotto l'auto: i suoi saltelli non scuotono la telecamera.
function CameraController.follow(roadPosition: Vector3)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	-- Va ripetuto: Roblox rimette la telecamera normale quando il personaggio appare.
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(roadPosition + CAMERA_OFFSET, roadPosition + LOOK_OFFSET)
end

-- Ridà la telecamera al personaggio, che cammina in lobby.
function CameraController.followCharacter(humanoid: Humanoid)
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraSubject = humanoid
		camera.CameraType = Enum.CameraType.Custom
	end
end

return CameraController

--!strict
-- Avvio del client. Non serve modificarlo: un nuovo Controller in Controllers parte da solo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loader = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Loader"))

Loader.run(script.Parent:WaitForChild("Controllers"))

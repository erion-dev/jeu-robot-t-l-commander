--!strict
-- Tout premier script du jeu : notre écran de chargement à la place de celui de Roblox. DecorController le retire quand le hangar est prêt.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Ecran = require(ReplicatedFirst:WaitForChild("Premier"):WaitForChild("Ecran")) :: any
local SECOURS = 45 -- secondes : quoi qu'il arrive, on finit par voir le jeu

Ecran.montrer("MECHA ROBOTNICS", "Préparation du hangar", 0)
ReplicatedFirst:RemoveDefaultLoadingScreen()
task.delay(SECOURS, function()
	Ecran.cacher(0.6)
end)

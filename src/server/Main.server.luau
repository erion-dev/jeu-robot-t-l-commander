--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent.Services
local Arene = require(Services.Arene)
local ModeleService = require(Services.ModeleService)
local RobotService = require(Services.RobotService)

print(`Robots : serveur démarré, version {require(ReplicatedStorage.Shared.Version)}`)
local departs = Arene.construire()
ModeleService.charger()
RobotService.demarrer(departs)

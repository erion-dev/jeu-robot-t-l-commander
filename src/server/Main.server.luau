--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent.Services
local Arene = require(Services.Arene)
local CombatService = require(Services.CombatService)
local IAService = require(Services.IAService)
local ModeleService = require(Services.ModeleService)
local RobotService = require(Services.RobotService)
local ViseeService = require(Services.ViseeService)

print(`Robots : serveur démarré, version {require(ReplicatedStorage.Shared.Version)}`)
local departs = Arene.construire()
ModeleService.charger()
CombatService.demarrer()
RobotService.demarrer(departs)
ViseeService.demarrer(RobotService.robotDe)
IAService.demarrer(1)

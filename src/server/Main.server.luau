--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Services = script.Parent.Services
local CarteService = require(Services.CarteService)
local CombatService = require(Services.CombatService)
local IAService = require(Services.IAService)
local ModeleService = require(Services.ModeleService)
local RobotService = require(Services.RobotService)
local ViseeService = require(Services.ViseeService)

print(`Robots : serveur démarré, version {require(ReplicatedStorage.Shared.Version)}`)
CarteService.construire()
ModeleService.charger()
CombatService.demarrer()
RobotService.demarrer()
ViseeService.demarrer(RobotService.robotDe)
IAService.demarrer()
CarteService.demarrer()

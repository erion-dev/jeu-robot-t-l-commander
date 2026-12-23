--[[
	Un robot IA qui a fait sortir un pilote de son robot va le chercher et le tue, à chaque niveau, même s'il s'enfuit à pied.
	  lune run dev/tests/chasse.test.luau [carte]
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serveur = require("./lib/serveur")
local Vector3 = roblox.Vector3
local PLAT = Vector3.new(1, 0, 1)
local nom = process.args[1] or "Arene"
serveur.garder(nom)
serveur.lancer()
local S, R = "src/server/Services/", "src/shared/Robots/"
local CombatService, CarteService = serveur.charger(S .. "CombatService.luau"), serveur.charger(S .. "CarteService.luau")
local RobotService = serveur.charger(S .. "RobotService.luau")
local Combat = serveur.charger(R .. "Combat.luau")
local Pilote, Murs = serveur.charger(R .. "Pilote.luau"), serveur.charger("src/shared/Cartes/Murs.luau")
local Liste, Difficultes = serveur.charger("src/shared/Cartes/Liste.luau"), serveur.charger(R .. "Difficultes.luau")
local carte = Liste.Cartes[nom]
local murs = Murs.nouveau(carte)
local ana = serveur.entrer("Ana")
serveur.avancer(0.5)
CarteService.aller(ana, nom)
serveur.avancer(1)

local function sien(): any
	return serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{ana.UserId}`)
end
local fuite = Vector3.zAxis
-- À pied, elle s'éloigne de lui à la vitesse de marche, en longeant les murs.
serveur.image = function(dt)
	if not ana:GetAttribute("APied") or ana:GetAttribute("Captif") or ana:GetAttribute("Mort") then
		return
	end
	local chasseur = serveur.monde:FindFirstChild("Robots"):FindFirstChild(ana:GetAttribute("Chasseur") or "")
	local r = ana.Character.PrimaryPart
	local pieds = r.Position - carte.Centre - Vector3.new(0, 3, 0)
	if chasseur then
		local d = (r.Position - chasseur.PrimaryPart.Position) * PLAT
		fuite = if d.Magnitude > 0.1 then d.Unit else fuite
	end
	local choix, record = pieds, -math.huge
	for a = -2.4, 2.4, 0.6 do
		local vers = fuite * math.cos(a) + fuite:Cross(Vector3.yAxis) * math.sin(a)
		local p = murs:aller(pieds, pieds + vers * 16 * dt, Murs.Pied)
		local note = ((p - pieds) * PLAT):Dot(fuite) + ((p - pieds) * PLAT).Magnitude * 0.4
		if note > record then
			choix, record = p, note
		end
	end
	r.CFrame += choix - pieds
end

local resume = {}
for niveau = 1, #Difficultes do
	local temps = {}
	for _ = 1, 3 do
		serveur.envoyer(ana, "Invoquer", niveau)
		serveur.avancer(0.5)
		RobotService.refaire(ana)
		-- Son robot ne bouge pas et ne tient plus qu'à un fil.
		local debut = serveur.temps
		repeat
			serveur.avancer(0.5)
			local m = sien()
			if m and not m:GetAttribute("Detruit") and not m:GetAttribute("Protege") and m:GetAttribute("Tete") > 6 then
				CombatService.user(m, m:GetAttribute("Tete") - 5)
			end
			-- Arrivé tout près, il vise la tête : sinon le plus facile peut mettre longtemps à la toucher.
			for _, ia in serveur.robots() do
				local vers = if m and ia ~= m then (m.PrimaryPart.Position - ia.PrimaryPart.Position) * PLAT else nil
				if vers and vers.Magnitude < 10 and vers.Magnitude > 1 then
					CombatService.frapper(ia, math.atan2(-vers.X, -vers.Z), Combat.site("Tete", vers.Magnitude))
				end
			end
		until ana:GetAttribute("APied") or serveur.temps - debut > 90
		assert(ana:GetAttribute("APied"), `niveau {niveau} : il ne détruit pas un robot immobile`)
		assert(ana:GetAttribute("Chasseur") and not ana:GetAttribute("Chasseur"):find("^Robot_%d"), "personne ne l'a fait sortir")
		debut = serveur.temps
		repeat
			serveur.avancer(0.25)
		until ana:GetAttribute("Mort") or serveur.temps - debut > 60
		local t = serveur.temps - debut
		assert(#serveur.erreurs == 0, serveur.erreurs[1])
		assert(ana:GetAttribute("Mort"), `{nom}, niveau {niveau} : toujours vivante après {t} s`)
		table.insert(temps, math.round(t))
		serveur.avancer(Pilote.Mort + 0.3)
		assert(not ana:GetAttribute("APied") and not sien():GetAttribute("Detruit"), "pas de robot neuf")
	end
	table.insert(resume, `niveau {niveau} : {table.concat(temps, ", ")} s`)
end
print(`chasse sur {nom} : OK, {table.concat(resume, " ; ")}`)

--!strict
-- Le train qui traverse une carte (Cartes/Pieges) : chaque écran dessine le sien d'après l'heure du serveur, et l'annonce avant qu'il
-- n'arrive : klaxon, feux rouges qui clignotent au bord de la voie. Les dégâts sont l'affaire du serveur.

local Pieges = require(game:GetService("ReplicatedStorage").Shared.Cartes.Pieges)
local Plan = require(game:GetService("ReplicatedStorage").Shared.Cartes.Plan)
local DecorController = require(script.Parent.DecorController)
local SonController = require(script.Parent.SonController)
local VisionController = require(script.Parent.VisionController)

local TrainController = {}

local CACHE = CFrame.new(0, -300, 0)

type Etat = { Carte: string, Parts: { { Part: BasePart, Place: CFrame } }, Feux: { BasePart }, Eteint: { Color3 }, Son: SonController.Boucle?, Tete: BasePart?, Prevenu: boolean, Visible: boolean, Allume: boolean? }
local etat: Etat? = nil

local function lacher()
	if etat and etat.Son then
		SonController.doser(etat.Son, 0)
	end
	etat = nil
end

local function trouver(c: Plan.Carte): Etat?
	if etat and etat.Carte == c.Nom then
		return etat
	end
	local dossier = DecorController.dossier()
	local parts, feux = DecorController.train(c.Nom)
	if not dossier or not parts or not feux then
		return nil
	end
	local eteint = {}
	for i, p in feux do
		eteint[i] = p.Color
	end
	local tete = parts[1] and parts[1].Part
	local neuf: Etat = { Carte = c.Nom, Parts = parts, Feux = feux, Eteint = eteint, Son = if tete then SonController.boucle("TrainRoule", tete) else nil, Tete = tete, Prevenu = false, Visible = true }
	etat = neuf
	return neuf
end

function TrainController.avancer(c: Plan.Carte, t: number)
	local x = c.Train
	if not x then
		if etat then
			lacher()
		end
		return
	end
	local e = trouver(c)
	if not e then
		return
	end
	local nez, sens, attente = Pieges.train(c, t)
	-- Les feux : ils clignotent dès que le train s'annonce, et jusqu'à ce qu'il soit passé.
	local presse = attente ~= nil or nez ~= nil
	local allume = presse and t % 0.7 < 0.35
	if allume ~= e.Allume then
		e.Allume = allume
		for i, p in e.Feux do
			p.Color = if allume then Color3.fromRGB(255, 40, 24) else e.Eteint[i]
			p.Material = if allume then Enum.Material.Neon else Enum.Material.SmoothPlastic
			local lampe = p:FindFirstChildOfClass("PointLight")
			if lampe then
				lampe.Enabled = allume
			end
		end
	end
	if presse and not e.Prevenu then
		e.Prevenu = true
		if attente and e.Tete then
			e.Tete.CFrame = x.Cadre * CFrame.new(-x.Course * 0.7 * sens, 6, 0) + c.Centre
			SonController.jouer("TrainKlaxon", e.Tete)
		end
	elseif not presse then
		e.Prevenu = false
	end
	if nez then
		e.Visible = true
		local cadre = (x.Cadre + c.Centre) * CFrame.new(nez, 0, 0) * (if sens > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0))
		-- Il tremble un peu sur ses rails.
		cadre *= CFrame.new(0, 0.05 * math.sin(t * 31), 0.05 * math.sin(t * 23))
		for _, p in e.Parts do
			p.Part.CFrame = cadre * p.Place
		end
		if e.Son then
			SonController.doser(e.Son, 1)
		end
		local camera = workspace.CurrentCamera
		if camera then
			local loin = math.abs((x.Cadre + c.Centre):PointToObjectSpace(camera.CFrame.Position).Z)
			VisionController.secouer(0.16 * math.clamp(1 - loin / 90, 0, 1))
		end
	elseif e.Visible then
		e.Visible = false
		for _, p in e.Parts do
			p.Part.CFrame = CACHE + c.Centre
		end
		if e.Son then
			SonController.doser(e.Son, 0)
		end
	end
end

return TrainController

--!strict
-- La particularité de chaque carte, côté serveur (les règles sont dans Shared/Cartes/Pieges) : la lave brûle, les barils explosent, le train
-- écrase. Tremplins, passages, eau et glace sont dans la conduite du robot (Conduite).
-- Les écrans lisent : l'attribut `Brule` d'un robot dans la lave, `Barils` de workspace.Arene.<carte> (un chiffre par baril, 0 : explosé), et
-- l'événement `PiegeVu` : ("Meche", carte, baril) ; ("Baril", carte, baril, touchés) ; ("Train", carte, touchés). Un touché : { Modele, Poussee, Haut },
-- et l'écran d'un joueur applique lui-même sa poussée.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Pieges = require(ReplicatedStorage.Shared.Cartes.Pieges)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local CarteService = require(script.Parent.CarteService)
local CombatService = require(script.Parent.CombatService)
local PiloteService = require(script.Parent.PiloteService)

local PiegeService = {}

local PAS = 0.1
local PLAT = Vector3.new(1, 0, 1)
local HAUT = Vector3.new(0, 1, 0)

type Baril = { Debout: boolean, Meche: number?, Par: Model?, Retour: number }
type Touche = { Modele: Model, Poussee: Vector3, Haut: number }
local barils: { [string]: { Baril } } = {}
local brules: { [Model]: number } = {} -- dernière brûlure
local fauches: { [Model]: number } = {} -- dernier choc du train
local evenement: RemoteEvent

local function pieds(c: Plan.Carte, x: any): Vector3
	return x.Racine.Position - c.Centre - HAUT * Arachnide.Racine.Hauteur * x.Taille
end

local function ecrire(c: Plan.Carte)
	local texte = ""
	for _, b in barils[c.Nom] do
		texte ..= if b.Debout then "1" else "0"
	end
	((workspace:FindFirstChild("Arene") :: Instance):FindFirstChild(c.Nom) :: Instance):SetAttribute("Barils", texte)
end

local function montrer(c: Plan.Carte, i: number, debout: boolean)
	Pieges.marquer(c, i, debout)
	local parts = CarteService.blocs(c.Nom)
	for k, b in c.Blocs do
		if b.Baril == i and parts then
			CarteService.afficher(parts[k], b, debout)
		end
	end
end

-- La mèche d'un baril s'allume : il explose un instant après.
local function allumer(c: Plan.Carte, i: number, par: Model?, retard: number?)
	local b = barils[c.Nom][i]
	if b.Debout and not b.Meche then
		b.Meche, b.Par = os.clock() + (retard or Pieges.Baril.Meche), par
		evenement:FireAllClients("Meche", c.Nom, i)
	end
end

local function exploser(c: Plan.Carte, i: number)
	local b, x = barils[c.Nom][i], Pieges.Baril
	b.Debout, b.Meche, b.Retour = false, nil, os.clock() + x.Retour
	montrer(c, i, false)
	ecrire(c)
	local place = c.Barils[i] + c.Centre + HAUT * 2
	local touches: { Touche } = {}
	for _, r in CombatService.presents(c.Nom) do
		local ecart = r.Racine.Position - place
		local loin = math.max(ecart.Magnitude - 7 * (r.Taille - 1), 0)
		if loin < x.Rayon then
			local part = math.clamp(1 - (loin - x.Plein) / (x.Rayon - x.Plein), 0.15, 1)
			if CombatService.subir(r.Modele, { Corps = x.Corps * part, Tete = x.Tete * part, Patte = x.Patte * part, Pattes = 3, Vitre = x.Vitre * part, Choc = x.Choc * part }, b.Par) and r.Taille == 1 then
				local plat = ecart * PLAT
				local poussee = (if plat.Magnitude > 0.5 then plat.Unit else Vector3.zero) * x.Poussee * part
				table.insert(touches, { Modele = r.Modele, Poussee = poussee, Haut = x.Haut * part })
				CombatService.bousculer(r.Modele, poussee, if part > 0.4 then x.Haut * part else nil)
			end
		end
	end
	PiloteService.peril(c.Nom, function(ici)
		return (ici - place).Magnitude < x.Rayon * 0.8
	end, HAUT * 40)
	-- Ses voisins sautent à leur tour.
	for k, autre in c.Barils do
		if k ~= i and (autre - c.Barils[i]).Magnitude < x.Rayon then
			allumer(c, k, b.Par, 0.16 + 0.1 * math.random())
		end
	end
	evenement:FireAllClients("Baril", c.Nom, i, touches)
	b.Par = nil
end

local function surveillerBarils(c: Plan.Carte, robots: { any })
	local maintenant = os.clock()
	for i, b in barils[c.Nom] do
		if b.Meche and maintenant >= b.Meche then
			exploser(c, i)
		elseif not b.Debout and maintenant >= b.Retour then
			-- Un baril neuf, seulement si personne n'est à sa place.
			local libre = true
			for _, r in robots do
				libre = libre and ((pieds(c, r) - c.Barils[i]) * PLAT).Magnitude > 9 * r.Taille
			end
			if libre then
				b.Debout = true
				montrer(c, i, true)
				ecrire(c)
			end
		end
		for _, r in if b.Debout then robots else {} do
			if r.Taille > 1 and ((pieds(c, r) - c.Barils[i]) * PLAT).Magnitude < 5 * r.Taille then
				allumer(c, i, r.Modele) -- le géant marche dessus
			end
		end
	end
end

local function bruler(c: Plan.Carte, robots: { any })
	local x, maintenant = Pieges.Lave, os.clock()
	for _, r in robots do
		-- Le géant est coulé dans ce métal-là : il ne craint rien.
		local dedans = r.Taille == 1 and r.Hauteur < 0.8 and Pieges.lave(c, pieds(c, r))
		if dedans and maintenant - (brules[r.Modele] or 0) >= x.Rythme then
			brules[r.Modele] = maintenant
			dedans = CombatService.subir(r.Modele, { Corps = x.Corps, Patte = x.Patte, Tete = if r.Corps <= 0 then x.Tete else nil })
		end
		if (r.Modele:GetAttribute("Brule") == true) ~= dedans then
			r.Modele:SetAttribute("Brule", if dedans then true else nil)
		end
	end
	PiloteService.peril(c.Nom, function(ici)
		return Pieges.lave(c, ici - c.Centre - HAUT * 3)
	end, HAUT * 18)
end

local function rouler(c: Plan.Carte, robots: { any })
	local x, maintenant = Pieges.Train, os.clock()
	local t = workspace:GetServerTimeNow()
	local nez, sens = Pieges.train(c, t)
	local train = c.Train
	if not nez or not train then
		return
	end
	local touches: { Touche } = {}
	local cap = train.Cadre.RightVector * sens
	for _, r in robots do
		local p = pieds(c, r)
		if maintenant - (fauches[r.Modele] or 0) > x.Repit and Pieges.fauche(c, p, t, 2.6 * r.Taille) then
			fauches[r.Modele] = maintenant
			if CombatService.subir(r.Modele, { Corps = x.Corps, Tete = x.Tete, Patte = x.Patte, Pattes = 3, Vitre = x.Vitre, Choc = x.Choc }) then
				-- Rejeté du côté où il était, dans le sens de la marche.
				local cote = train.Cadre:PointToObjectSpace(p).Z
				local poussee = (cap * 0.7 - train.Cadre.LookVector * (if cote >= 0 then 1 else -1)).Unit * x.Poussee
				if r.Taille == 1 then
					CombatService.bousculer(r.Modele, poussee, x.Haut)
				else
					poussee = Vector3.zero
				end
				table.insert(touches, { Modele = r.Modele, Poussee = poussee, Haut = x.Haut })
			end
		end
	end
	PiloteService.peril(c.Nom, function(ici)
		return Pieges.fauche(c, ici - c.Centre - HAUT * 3, t, 0.6)
	end, cap * 60 + HAUT * 30)
	if #touches > 0 then
		evenement:FireAllClients("Train", c.Nom, touches)
	end
end

function PiegeService.demarrer()
	evenement = Instance.new("RemoteEvent")
	evenement.Name = "PiegeVu"
	evenement.Parent = ReplicatedStorage
	for nom, c in Liste.Cartes do
		barils[nom] = {}
		for i in c.Barils do
			barils[nom][i] = { Debout = true, Retour = 0 }
		end
		if #c.Barils > 0 then
			ecrire(c)
		end
	end
	CombatService.surImpact(function(nom, place, rayon, auteur)
		local c = Liste.Cartes[nom]
		for i, p in if c then c.Barils else {} do
			local ecart = place - c.Centre - p
			if (ecart * PLAT).Magnitude < rayon + 2.4 and ecart.Y > -3 - rayon and ecart.Y < 6 + rayon then
				allumer(c, i, auteur)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(PAS)
			for nom, c in Liste.Cartes do
				if #c.Laves + #c.Barils == 0 and not c.Train then
					continue
				end
				local robots = CombatService.presents(nom)
				if #robots == 0 and #c.Barils == 0 then
					continue
				end
				if #c.Laves > 0 then
					bruler(c, robots)
				end
				if #c.Barils > 0 then
					surveillerBarils(c, robots)
				end
				if c.Train then
					rouler(c, robots)
				end
			end
			for modele in brules do
				if not modele:IsDescendantOf(workspace) then
					brules[modele] = nil
				end
			end
			for modele in fauches do
				if not modele:IsDescendantOf(workspace) then
					fauches[modele] = nil
				end
			end
		end
	end)
end

return PiegeService

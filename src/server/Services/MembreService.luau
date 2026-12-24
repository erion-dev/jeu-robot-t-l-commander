--!strict
-- Pattes arrachées, robots détruits, armes et grenades présents dans l'arène : une petite fiche par objet dans workspace.Membres.
-- Les écrans les dessinent (MembreController) d'après ses attributs :
--   Genre (voir Armes), Cote (D, G : pattes), Etat (Main, Vol, Sol), Porteur (nom du robot), Arme (prête à partir), Coups (avant de se briser),
--   Depart, Vitesse, Debut, Lance (en vol), Place (au sol ou collée), Casse (vient de se briser, à `Lieu`).
--   Épave : Pattes (celles qui lui restent), Robot (nom du robot qu'elle était).
--   Taille : ce qui tombe d'un géant garde sa taille. Personne ne peut le ramasser.
--   Grenade : Lanceur, Etat Colle, Saute (heure du serveur où elle explose) ; collée à un robot, `Place` est dans le repère de la
--   racine que donne sa valeur `Cible`.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Armes = require(ReplicatedStorage.Shared.Robots.Armes)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Epave = require(ReplicatedStorage.Shared.Robots.Epave)
local Membre = require(ReplicatedStorage.Shared.Robots.Membre)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local CarteService = require(script.Parent.CarteService)

local MembreService = {}

export type Objet = {
	Fiche: Configuration,
	Genre: string,
	Explose: ((Vector3) -> ())?, -- grenade : quand la mèche est finie
	Fin: number, -- fin de la mèche
	Cible: BasePart?, -- robot où elle est collée
	Etat: "Main" | "Vol" | "Sol" | "Colle",
	Porteur: Model?,
	Auteur: Model?, -- celui qui l'a lancée ; nil : elle ne blesse personne
	Coups: number,
	Position: Vector3,
	Depart: Vector3,
	Vitesse: Vector3,
	Debut: number,
	Sol: number, -- depuis quand elle est par terre
}

-- Ce qu'une patte lancée par `auteur` peut toucher, et la suite d'une touche sur un robot (posés par CombatService).
type Obstacles = (Model?) -> RaycastParams
type Touche = (Objet, Model, RaycastResult, Vector3) -> boolean
-- Une épave lancée vient d'exploser ici, sur ce robot ou sur le décor.
type Eclate = (Objet, Vector3, Model?) -> ()
-- Un objet lancé passe d'ici à là.
type Passe = (Objet, Vector3, Vector3) -> ()

local objets: { Objet } = {}
local rayonSol = RaycastParams.new()
rayonSol.FilterType = Enum.RaycastFilterType.Include
local autourSol = OverlapParams.new()
autourSol.FilterType = Enum.RaycastFilterType.Include
local dossier: Folder

local function retirer(o: Objet, casse: boolean)
	local i = table.find(objets, o)
	if i then
		table.remove(objets, i)
	end
	o.Porteur = nil
	if casse then
		o.Fiche:SetAttribute("Lieu", o.Position)
		o.Fiche:SetAttribute("Casse", true)
	end
	task.delay(0.2, o.Fiche.Destroy, o.Fiche) -- le temps que les écrans voient `Casse`
end

local function voler(o: Objet, depart: Vector3, vitesse: Vector3, auteur: Model?)
	o.Etat, o.Porteur, o.Auteur = "Vol", nil, auteur
	o.Position, o.Depart, o.Vitesse, o.Debut = depart, depart, vitesse, workspace:GetServerTimeNow()
	local f = o.Fiche
	f:SetAttribute("Depart", depart)
	f:SetAttribute("Vitesse", vitesse)
	f:SetAttribute("Debut", o.Debut)
	f:SetAttribute("Lance", auteur ~= nil)
	f:SetAttribute("Porteur", nil)
	f:SetAttribute("Arme", nil)
	f:SetAttribute("Etat", "Vol")
end

local function poser(o: Objet, place: Vector3)
	local cap = math.atan2(-o.Vitesse.X, -o.Vitesse.Z)
	o.Etat, o.Auteur, o.Position, o.Sol = "Sol", nil, place, os.clock()
	local couche, hauteur = CFrame.Angles(0, 0, math.pi / 2), 0.35
	if o.Genre == "Epave" then
		couche = Epave.couche(math.random())
		hauteur = Epave.hauteur(couche, o.Fiche:GetAttribute("Pattes") :: string)
	end
	hauteur *= Taille.de(o.Fiche)
	o.Fiche:SetAttribute("Place", CFrame.new(place + Vector3.new(0, hauteur, 0)) * CFrame.Angles(0, cap, 0) * couche)
	o.Fiche:SetAttribute("Etat", "Sol")
end

-- La grenade se colle là où elle touche ; sa mèche courte commence. `modele` : robot touché.
local function coller(o: Objet, place: Vector3, modele: Model?)
	o.Etat, o.Position, o.Fin = "Colle", place, math.min(o.Fin, os.clock() + Combat.Grenade.Colle)
	local racine = if modele then modele.PrimaryPart else nil
	local repere = CFrame.new(place) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	if racine then
		-- Les zones touchées sont plus larges que le robot : on la rapproche de lui.
		repere += (racine.Position - place) * Vector3.new(0.18, 0, 0.18)
		repere = racine.CFrame:ToObjectSpace(repere)
	end
	o.Cible = racine
	local f = o.Fiche
	;(f:FindFirstChild("Cible") :: ObjectValue).Value = racine
	f:SetAttribute("Place", repere)
	f:SetAttribute("Saute", workspace:GetServerTimeNow() + o.Fin - os.clock())
	f:SetAttribute("Etat", "Colle")
end

-- Collée à un robot, elle le suit ; s'il disparaît, elle retombe.
local function suivre(o: Objet)
	local racine = o.Cible
	if not racine then
		return
	elseif racine:IsDescendantOf(workspace) then
		o.Position = racine.CFrame:PointToWorldSpace((o.Fiche:GetAttribute("Place") :: CFrame).Position)
	else
		o.Cible = nil
		voler(o, o.Position, Vector3.zero, o.Auteur)
	end
end

-- Objets de ce genre sur cette carte ; nil : armes tombées du ciel.
local function nombre(carte: Plan.Carte, genre: string?): number
	local n = 0
	for _, o in objets do
		if (o.Genre == genre or (genre == nil and table.find(Armes.AuSol, o.Genre))) and Liste.ici(o.Position) == carte then
			n += 1
		end
	end
	return n
end

-- Le pilote de cette épave est encore à pied : il peut avoir besoin d'y remonter, elle ne disparaît pas.
local function attendue(o: Objet): boolean
	if o.Genre == "Epave" then
		for _, joueur in Players:GetPlayers() do
			if joueur:GetAttribute("APied") and o.Fiche:GetAttribute("Robot") == `Robot_{joueur.UserId}` then
				return true
			end
		end
	end
	return false
end

-- Nouvel objet, qui retombe : une patte arrachée (`cote`), une arme ou un robot détruit. `details` : autres attributs de sa fiche.
function MembreService.creer(genre: string, cote: string?, depart: Vector3, vitesse: Vector3, details: { [string]: any }?): Objet
	local maximum = if genre == "Patte" then Membre.Maximum elseif genre == "Epave" then Membre.Epave.Maximum else math.huge
	local carte = Liste.ici(depart)
	if nombre(carte, genre) >= maximum then
		-- La plus ancienne s'en va, de préférence une que personne n'attend.
		local choix: Objet? = nil
		for _, o in objets do
			if o.Genre == genre and o.Etat ~= "Main" and Liste.ici(o.Position) == carte then
				local libre = not attendue(o)
				choix = if libre then o else choix or o
				if libre then
					break
				end
			end
		end
		if choix then
			retirer(choix, false)
		end
	end
	local fiche = Instance.new("Configuration")
	fiche.Name = genre
	fiche:SetAttribute("Genre", genre)
	fiche:SetAttribute("Cote", cote)
	fiche:SetAttribute("Coups", Armes.Liste[genre].Coups)
	for nom, valeur in details or {} do
		fiche:SetAttribute(nom, valeur)
	end
	local o: Objet = {
		Fiche = fiche,
		Genre = genre,
		Explose = nil,
		Fin = math.huge,
		Cible = nil,
		Etat = "Vol",
		Porteur = nil,
		Auteur = nil,
		Coups = Armes.Liste[genre].Coups,
		Position = depart,
		Depart = depart,
		Vitesse = vitesse,
		Debut = 0,
		Sol = 0,
	}
	voler(o, depart, vitesse, nil)
	table.insert(objets, o)
	fiche.Parent = dossier
	return o
end

-- Grenade lancée par `auteur` : `explose` est appelé là où elle saute.
function MembreService.grenade(depart: Vector3, vitesse: Vector3, auteur: Model, explose: (Vector3) -> ())
	local o = MembreService.creer("Grenade", nil, depart, vitesse)
	o.Explose, o.Fin = explose, os.clock() + Combat.Grenade.Meche
	o.Fiche:SetAttribute("Lanceur", auteur.Name)
	local cible = Instance.new("ObjectValue")
	cible.Name = "Cible"
	cible.Parent = o.Fiche
	voler(o, depart, vitesse, auteur)
end

function MembreService.donner(o: Objet, porteur: Model)
	o.Etat, o.Porteur, o.Auteur = "Main", porteur, nil
	o.Fiche:SetAttribute("Porteur", porteur.Name)
	o.Fiche:SetAttribute("Etat", "Main")
end

function MembreService.porte(modele: Model): Objet?
	for _, o in objets do
		if o.Porteur == modele then
			return o
		end
	end
	return nil
end

function MembreService.armer(o: Objet, oui: boolean)
	o.Fiche:SetAttribute("Arme", if oui then true else nil)
end

-- `auteur` nil : simplement lâchée.
function MembreService.lancer(o: Objet, depart: Vector3, vitesse: Vector3, auteur: Model?)
	voler(o, depart, vitesse, auteur)
end

-- Use la patte ; brisée, elle disparaît.
function MembreService.user(o: Objet, coups: number)
	o.Coups -= coups
	o.Fiche:SetAttribute("Coups", math.max(o.Coups, 0))
	if o.Coups <= 0 then
		retirer(o, true)
	end
end

-- L'objet sert à autre chose : il disparaît sans se briser.
function MembreService.prendre(o: Objet)
	retirer(o, false)
end

-- Patte (ou épave) au sol la plus proche, de n'importe quel côté. `sauf` : pas ce qui reste du robot de ce nom.
function MembreService.autour(moi: Vector3, portee: number, genre: string?, sauf: string?): Objet?
	local choix, record = nil, portee
	for _, o in objets do
		local loin = (o.Position - moi).Magnitude
		if o.Genre == (genre or "Patte") and o.Etat == "Sol" and loin < record and Taille.de(o.Fiche) == 1 and not (sauf and o.Fiche:GetAttribute("Robot") == sauf) then
			choix, record = o, loin
		end
	end
	return choix
end

-- Armes par terre sur cette carte, que personne ne tient : où elles sont.
function MembreService.armes(carte: Plan.Carte): { Vector3 }
	local liste = {}
	for _, o in objets do
		if o.Etat == "Sol" and table.find(Armes.AuSol, o.Genre) and Liste.ici(o.Position) == carte then
			table.insert(liste, o.Position)
		end
	end
	return liste
end

-- Objet au sol que touche la pince tendue de `moi` vers `lacet`.
function MembreService.proche(moi: Vector3, lacet: number): Objet?
	local choix, record = nil, Combat.RayonRamasser
	for _, o in objets do
		if o.Etat == "Sol" and math.abs(o.Position.Y - moi.Y) < 7 and Taille.de(o.Fiche) == 1 then
			local ecart = Combat.ecartPince(moi, lacet, o.Position) - (if o.Genre == "Epave" then Membre.Epave.Large else 0)
			if ecart < record then
				choix, record = o, ecart
			end
		end
	end
	return choix
end

-- Plus rien par terre, en vol ni dans les pinces sur cette carte : une partie commence.
function MembreService.vider(carte: Plan.Carte)
	for _, o in table.clone(objets) do
		if Liste.ici(o.Position) == carte then
			retirer(o, false)
		end
	end
end

-- Le décor vient de se casser : ce qui était posé dessus retombe.
function MembreService.decrocher(carte: Plan.Carte)
	for _, o in objets do
		if o.Etat == "Sol" and Liste.ici(o.Position) == carte and not workspace:Raycast(o.Position + Vector3.new(0, 0.5, 0), Vector3.new(0, -1.5, 0), rayonSol) then
			voler(o, o.Position, Vector3.zero, nil)
		elseif o.Etat == "Colle" and not o.Cible and Liste.ici(o.Position) == carte and #workspace:GetPartBoundsInRadius(o.Position, 1.2, autourSol) == 0 then
			voler(o, o.Position, Vector3.zero, o.Auteur)
		end
	end
end

local tours: { [string]: number } = {} -- dernière arme tombée sur chaque carte

-- Une arme tombe du ciel, jamais deux fois la même de suite, s'il y en a moins de `maximum` sur la carte.
function MembreService.larguer(carte: Plan.Carte, maximum: number)
	if #carte.Largages == 0 or nombre(carte) >= maximum then
		return
	end
	local tour = ((tours[carte.Nom] or math.random(#Armes.AuSol)) + math.random(#Armes.AuSol - 1) - 1) % #Armes.AuSol + 1
	tours[carte.Nom] = tour
	local plafond = carte.Plafond
	local place = carte.Centre + carte.Largages[math.random(#carte.Largages)] + Vector3.new(0, if plafond then plafond - 5 else 45, 0)
	MembreService.creer(Armes.AuSol[tour], nil, place, Vector3.new(math.random() - 0.5, -20, math.random() - 0.5) * 2)
end

local function avancer(o: Objet, obstacles: Obstacles, touche: Touche, eclate: Eclate, passe: Passe)
	local position, vitesse = Membre.vol(o.Depart, o.Vitesse, workspace:GetServerTimeNow() - o.Debut)
	local delta = position - o.Position
	if delta.Magnitude < 1e-3 then
		return
	end
	local resultat = workspace:Spherecast(o.Position, if o.Genre == "Epave" then Membre.Epave.Rayon else Membre.Rayon, delta, obstacles(o.Auteur))
	if o.Auteur and not o.Explose then
		passe(o, o.Position, o.Position + delta.Unit * (if resultat then resultat.Distance else delta.Magnitude))
	end
	if not resultat then
		o.Position = position
		if position.Y < -30 then
			retirer(o, false)
		end
		return
	end
	local place = o.Position + delta.Unit * math.max(resultat.Distance - 0.05, 0)
	local modele = resultat.Instance:FindFirstAncestorOfClass("Model")
	if o.Explose then
		coller(o, place, if modele and modele:GetAttribute("Tete") then modele else nil)
		return
	end
	if o.Genre == "Epave" and o.Auteur then
		-- Lancée, elle explose au premier choc : personne ne pourra la reprendre.
		if modele then
			touche(o, modele, resultat, vitesse)
		end
		o.Position = place
		retirer(o, true)
		eclate(o, place, modele)
		return
	end
	if modele and o.Auteur and touche(o, modele, resultat, vitesse) then
		return -- brisée
	end
	local apres = Membre.rebond(vitesse, resultat.Normal, o.Genre == "Epave")
	if apres then
		voler(o, place, apres, nil)
	else
		o.Vitesse = vitesse
		poser(o, resultat.Position)
	end
end

function MembreService.demarrer(obstacles: Obstacles, touche: Touche, eclate: Eclate, passe: Passe)
	dossier = Instance.new("Folder")
	dossier.Name = "Membres"
	dossier.Parent = workspace
	rayonSol.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	autourSol.FilterDescendantsInstances = rayonSol.FilterDescendantsInstances
	-- De temps en temps, une arme tombe du ciel dans chaque arène où l'on joue.
	for _, carte in Liste.Cartes do
		if #carte.Largages == 0 then
			continue
		end
		task.spawn(function()
			while true do
				while CarteService.presents(carte.Nom) == 0 do
					task.wait(1)
				end
				task.wait(Armes.Premiere)
				while CarteService.presents(carte.Nom) > 0 do
					MembreService.larguer(carte, Armes.Maximum)
					task.wait(Armes.Delai)
				end
			end
		end)
	end
	RunService.Heartbeat:Connect(function()
		for _, o in table.clone(objets) do
			if o.Etat == "Vol" then
				avancer(o, obstacles, touche, eclate, passe)
			elseif o.Etat == "Colle" then
				suivre(o)
			elseif o.Etat == "Sol" then
				local carte = Liste.ici(o.Position)
				local perdu = o.Position.Y > Membre.HautMax or not Plan.dedans(carte, o.Position - carte.Centre, 0)
				local duree = if perdu then 3 elseif o.Genre == "Patte" then Membre.Duree elseif o.Genre == "Epave" then Membre.Epave.Duree else math.huge
				if os.clock() - o.Sol > duree and (perdu or not attendue(o)) then
					retirer(o, false)
				end
			end
			if o.Explose and os.clock() >= o.Fin and table.find(objets, o) then
				retirer(o, false)
				o.Explose(o.Position)
			end
		end
	end)
end

return MembreService

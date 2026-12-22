--!strict
-- Pattes arrachées présentes dans l'arène : une petite fiche par patte dans workspace.Membres. Les écrans les
-- dessinent (MembreController) d'après ses attributs :
--   Cote (D, G), Etat (Main, Vol, Sol), Porteur (nom du robot), Arme (prête à partir), Coups (avant de se briser),
--   Depart, Vitesse, Debut, Lance (en vol), Place (au sol), Casse (vient de se briser).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Membre = require(ReplicatedStorage.Shared.Robots.Membre)

local MembreService = {}

export type Objet = {
	Fiche: Configuration,
	Etat: "Main" | "Vol" | "Sol",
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

local objets: { Objet } = {}
local dossier: Folder

local function retirer(o: Objet, casse: boolean)
	local i = table.find(objets, o)
	if i then
		table.remove(objets, i)
	end
	o.Porteur = nil
	if casse then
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
	o.Fiche:SetAttribute("Place", CFrame.new(place + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, cap, 0) * CFrame.Angles(0, 0, math.pi / 2))
	o.Fiche:SetAttribute("Etat", "Sol")
end

-- Nouvelle patte arrachée, qui retombe.
function MembreService.creer(cote: string, depart: Vector3, vitesse: Vector3): Objet
	if #objets >= Membre.Maximum then
		for _, o in objets do
			if o.Etat ~= "Main" then
				retirer(o, false)
				break
			end
		end
	end
	local fiche = Instance.new("Configuration")
	fiche.Name = "Patte"
	fiche:SetAttribute("Cote", cote)
	fiche:SetAttribute("Coups", Membre.Coups)
	local o: Objet = {
		Fiche = fiche,
		Etat = "Vol",
		Porteur = nil,
		Auteur = nil,
		Coups = Membre.Coups,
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

-- Patte au sol que touche la pince tendue de `moi` vers `lacet`.
function MembreService.proche(moi: Vector3, lacet: number): Objet?
	local choix, record = nil, Combat.RayonRamasser
	for _, o in objets do
		if o.Etat == "Sol" and math.abs(o.Position.Y - moi.Y) < 7 then
			local ecart = Combat.ecartPince(moi, lacet, o.Position)
			if ecart < record then
				choix, record = o, ecart
			end
		end
	end
	return choix
end

local function avancer(o: Objet, obstacles: Obstacles, touche: Touche)
	local position, vitesse = Membre.vol(o.Depart, o.Vitesse, workspace:GetServerTimeNow() - o.Debut)
	local delta = position - o.Position
	if delta.Magnitude < 1e-3 then
		return
	end
	local resultat = workspace:Spherecast(o.Position, 0.8, delta, obstacles(o.Auteur))
	if not resultat then
		o.Position = position
		if position.Y < -30 then
			retirer(o, false)
		end
		return
	end
	local place = o.Position + delta.Unit * math.max(resultat.Distance - 0.05, 0)
	local modele = resultat.Instance:FindFirstAncestorOfClass("Model")
	if modele and o.Auteur and touche(o, modele, resultat, vitesse) then
		return -- brisée
	end
	local apres = Membre.rebond(vitesse, resultat.Normal)
	if apres then
		voler(o, place, apres, nil)
	else
		o.Vitesse = vitesse
		poser(o, resultat.Position)
	end
end

function MembreService.demarrer(obstacles: Obstacles, touche: Touche)
	dossier = Instance.new("Folder")
	dossier.Name = "Membres"
	dossier.Parent = workspace
	RunService.Heartbeat:Connect(function()
		for _, o in table.clone(objets) do
			if o.Etat == "Vol" then
				avancer(o, obstacles, touche)
			elseif o.Etat == "Sol" and os.clock() - o.Sol > Membre.Duree then
				retirer(o, false)
			end
		end
	end)
end

return MembreService

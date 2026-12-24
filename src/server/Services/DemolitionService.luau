--!strict
-- Combat de boss : le robot géant casse le décor qu'il touche, frappe ou brûle (Shared/Cartes/Demolition dit ce qui se casse). Un bloc cassé
-- reste là, invisible : il n'arrête plus ni robots, ni tirs, ni joueurs. Ce qui ne repose plus sur rien tombe un instant après.
-- Les écrans lisent l'attribut `Casse` de workspace.Arene.<carte> (Demolition.ecrire), et l'événement `CasseVue` leur dit d'où vient le
-- choc : (carte, numéros, place, sens, force). Tout est remis en place au début et à la fin d'une partie.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Demolition = require(ReplicatedStorage.Shared.Cartes.Demolition)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local CarteService = require(script.Parent.CarteService)
local MembreService = require(script.Parent.MembreService)

local DemolitionService = {}

local PAS = 0.1 -- secondes entre deux regards sur le géant
local CHUTE = 0.18 -- ce qui ne tient plus tombe après ce temps
-- Ce que touche son corps, en studs pour un robot ordinaire, puis ses pattes : plus bas, mais plus large.
local CORPS = { Rayon = 4, Bas = 2.6, Haut = 9.2 }
local PATTES = { Rayon = 6, Bas = Plan.Marche / 2.8 + 0.05, Haut = 3.6 }

type Etat = { Casses: { [number]: boolean }, Nombre: number, Attente: { number }, Tombe: number, Sens: Vector3 }
local etats: { [string]: Etat } = {} -- cartes où quelque chose peut être cassé en ce moment
local evenement: RemoteEvent
local suites: { (Plan.Carte, { number }?) -> () } = {}

-- Appelé quand des éléments viennent d'être cassés (leurs numéros), ou que tout est réparé (nil).
function DemolitionService.surChangement(faire: (Plan.Carte, { number }?) -> ())
	table.insert(suites, faire)
end

local function ecrire(carte: Plan.Carte, etat: Etat?)
	local dossier = (workspace:FindFirstChild("Arene") :: Instance):FindFirstChild(carte.Nom) :: Instance
	dossier:SetAttribute("Casse", if etat and etat.Nombre > 0 then Demolition.ecrire(etat.Casses, #Demolition.elements(carte)) else nil)
end

local function montrer(carte: Plan.Carte, i: number, debout: boolean)
	Demolition.marquer(carte, i, not debout)
	local parts = CarteService.blocs(carte.Nom)
	for _, k in if parts then Demolition.elements(carte)[i].Blocs else {} do
		CarteService.afficher(parts[k], carte.Blocs[k], not carte.Blocs[k].Casse)
	end
end

local function casser(carte: Plan.Carte, etat: Etat, numeros: { number }, place: Vector3, sens: Vector3, force: number)
	local neufs = {}
	for _, i in numeros do
		if not etat.Casses[i] then
			etat.Casses[i] = true
			etat.Nombre += 1
			montrer(carte, i, false)
			table.insert(neufs, i)
		end
	end
	if #neufs == 0 then
		return
	end
	ecrire(carte, etat)
	evenement:FireAllClients(carte.Nom, neufs, place, sens, force)
	MembreService.decrocher(carte)
	local perdus = Demolition.perdus(Demolition.elements(carte), etat.Casses)
	if #perdus > 0 then
		if #etat.Attente == 0 then
			etat.Tombe = os.clock() + CHUTE
		end
		etat.Attente, etat.Sens = perdus, sens
	end
	for _, faire in suites do
		faire(carte, neufs)
	end
end

-- Un choc du géant à cette place du monde : tout ce qui se casse à moins de `rayon`, vu de dessus, entre ces deux hauteurs.
function DemolitionService.choc(carte: Plan.Carte, place: Vector3, rayon: number, bas: number, haut: number, sens: Vector3, force: number)
	local etat = etats[carte.Nom]
	if etat then
		local p = place - carte.Centre
		local touches = Demolition.touches(Demolition.elements(carte), etat.Casses, Vector3.new(p.X, 0, p.Z), rayon, bas - carte.Centre.Y, haut - carte.Centre.Y)
		casser(carte, etat, touches, place, sens, force)
	end
end

-- Un tir du géant a touché ce bloc.
function DemolitionService.toucher(carte: Plan.Carte, bloc: Instance, place: Vector3, sens: Vector3)
	local etat = etats[carte.Nom]
	local i = bloc:GetAttribute("Element")
	if etat and typeof(i) == "number" and bloc:IsDescendantOf(workspace:FindFirstChild("Arene") :: Instance) then
		casser(carte, etat, { i }, place, sens, 0.7)
	end
end

-- Un combat de boss commence sur cette carte : à partir de maintenant, elle se casse.
function DemolitionService.armer(carte: Plan.Carte)
	DemolitionService.reparer(carte)
	CarteService.lever(carte, true)
	etats[carte.Nom] = { Casses = {}, Nombre = 0, Attente = {}, Tombe = 0, Sens = Vector3.zero }
end

-- Tout est remis en place, et plus rien ne se casse.
function DemolitionService.reparer(carte: Plan.Carte)
	local etat = etats[carte.Nom]
	etats[carte.Nom] = nil
	CarteService.lever(carte, false)
	if not etat or etat.Nombre == 0 then
		return
	end
	for i in etat.Casses do
		montrer(carte, i, true)
	end
	ecrire(carte, nil)
	for _, faire in suites do
		faire(carte, nil)
	end
end

function DemolitionService.casses(nom: string): number
	local etat = etats[nom]
	return if etat then etat.Nombre else 0
end

local function avancer()
	local dossier = workspace:FindFirstChild("Robots")
	for nom, etat in etats do
		local carte = Liste.Cartes[nom]
		if #etat.Attente > 0 and os.clock() >= etat.Tombe then
			local perdus = etat.Attente
			etat.Attente = {}
			casser(carte, etat, perdus, Vector3.zero, etat.Sens, 0)
		end
		for _, modele in if dossier then dossier:GetChildren() else {} do
			local k = Taille.de(modele)
			local r = if modele:IsA("Model") then modele.PrimaryPart else nil
			if k > 1 and r and modele:GetAttribute("Carte") == nom and not modele:GetAttribute("Detruit") and not modele:GetAttribute("Gele") then
				local sol = r.Position.Y - Arachnide.Racine.Hauteur * k
				local v = r.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				local sens = if v.Magnitude > 1 then v.Unit else Vector3.zero
				local force = math.clamp(v.Magnitude / 30, 0.4, 1.2)
				for _, x in { CORPS, PATTES } do
					DemolitionService.choc(carte, r.Position, x.Rayon * k, sol + x.Bas * k, sol + x.Haut * k, sens, force)
				end
			end
		end
	end
end

function DemolitionService.demarrer()
	evenement = Instance.new("RemoteEvent")
	evenement.Name = "CasseVue"
	evenement.Parent = ReplicatedStorage
	local attente = 0
	RunService.Heartbeat:Connect(function(dt)
		attente += dt
		if attente >= PAS then
			attente = 0
			avancer()
		end
	end)
end

return DemolitionService

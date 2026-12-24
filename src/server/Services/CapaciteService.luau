--!strict
-- Capacités des robots (Robots/Capacites) : filet de l'arachnide, harpon du scorpion, carapace du crabe. Le serveur seul décide de ce
-- qu'elles touchent ; il se sert pour cela des outils de CombatService (`brancher`), qui garde la vie de chacun.
-- Attributs d'un robot : `Capacite` (« Pret », « Active » ou « Vide »), `CapaciteRepos` (secondes à attendre, écrit avant « Vide »),
-- `Entrave` (vitesse qui lui reste dans un filet), `Carapace` (fermée).
-- Événement `CapaciteVue` (tous les écrans) : robot, étape (« Part », « Touche », « Rate », « Ferme », « Ouvre ») et détails.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Capacites = require(ReplicatedStorage.Shared.Robots.Capacites)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Conduite = require(ReplicatedStorage.Shared.Robots.Conduite)
local Turbo = require(ReplicatedStorage.Shared.Robots.Turbo)

export type Outils = {
	Robots: { [Model]: any },
	De: (Player) -> any,
	Vivant: (any) -> boolean,
	Libre: (any) -> boolean, -- il peut agir : debout, pas sonné, pas tenu
	Proteger: (any) -> (), -- il attaque : il n'est plus protégé
	Rayon: (any) -> RaycastParams,
	Assener: (any, any, string, number?, Vector3, number, number, Vector3) -> (boolean, boolean, Vector3),
	Autour: (any, Vector3, number) -> { any },
	Ligne: (any, Vector3, Vector3, number?) -> (),
	Souffler: (any, Vector3, number) -> (),
	Heurter: (any, Vector3, number) -> (),
	Garder: (any) -> (),
}
type Vol = { Auteur: any, Genre: "Filet" | "Harpon", Numero: number, Position: Vector3, Vers: Vector3, Reste: number }
type Etat = { Retour: number, Empetre: number, Traine: number, Ferme: number, Fin: number, Stocke: number }

local CapaciteService = {}

local outils: Outils
local etats: { [Model]: Etat } = {}
local vols: { Vol } = {}
local evenement: RemoteEvent
local numero = 0

local function etat(r: any): Etat
	local e = etats[r.Modele]
	if not e then
		e = { Retour = 0, Empetre = 0, Traine = 0, Ferme = 0, Fin = 0, Stocke = 0 }
		etats[r.Modele] = e
		r.Modele.Destroying:Connect(function()
			etats[r.Modele] = nil
		end)
	end
	return e
end

local function vider(r: any, repos: number)
	etat(r).Retour = os.clock() + repos
	r.Modele:SetAttribute("CapaciteRepos", repos)
	r.Modele:SetAttribute("Capacite", "Vide")
end

-- Celui-ci est tiré par la chaîne, vers un robot ou vers un point.
local function tirer(r: any, vers: BasePart?, point: Vector3?, arret: number, haut: number): Conduite.Traine
	local x = Capacites.Harpon
	local traine: Conduite.Traine = { Vers = vers, Point = point, Vitesse = x.Traction, Arret = arret, Reste = x.Duree }
	etat(r).Traine = os.clock() + x.Duree + 0.4
	r.Pousse = os.clock()
	if r.Pousser then
		(r.Pousser :: any)(Vector3.zero, if haut > 0 then haut else nil, traine)
	end
	return traine
end

local function vu(r: any, etape: string, details: any)
	evenement:FireAllClients(r.Modele, etape, details)
end

local function rater(v: Vol, place: Vector3, normale: Vector3?)
	local r = v.Auteur
	local x = (Capacites :: any)[v.Genre]
	if outils.Vivant(r) then
		vider(r, x.Repos * x.Rate)
	end
	vu(r, "Rate", { Genre = v.Genre, Numero = v.Numero, Place = place, Normale = normale })
end

local function toucherRobot(v: Vol, cible: any, place: Vector3)
	local r = v.Auteur
	local x = (Capacites :: any)[v.Genre]
	local arrachee, bloque, poussee = outils.Assener(r, cible, "Corps", nil, v.Vers, x.Corps, x.Choc, Vector3.zero)
	local details: any = { Genre = v.Genre, Numero = v.Numero, Place = place, Cible = cible.Modele, Zone = "Corps", Arrachee = arrachee, Bloque = bloque, Poussee = poussee, Lourd = false }
	if outils.Vivant(r) then
		vider(r, x.Repos)
	end
	local abrite = bloque or cible.Modele:GetAttribute("Carapace") == true
	if not outils.Vivant(cible) then
		vu(r, "Touche", details)
		return
	end
	if v.Genre == "Filet" then
		if not abrite then
			local geant = cible.Taille > 1
			local duree = if geant then x.Geant.Duree else x.Duree
			local e = etat(cible)
			e.Empetre = os.clock() + duree
			cible.Modele:SetAttribute("Entrave", if geant then x.Geant.Allure else x.Allure)
			details.Duree = duree
		end
	elseif not (cible.Modele:GetAttribute("Prise") or r.Modele:GetAttribute("Prise")) and outils.Vivant(r) then
		-- Un robot en garde, dans sa carapace ou géant ne bouge pas : c'est le scorpion qui est tiré vers lui.
		if abrite or cible.Taille > 1 then
			local arret = x.Arret + (cible.Taille - 1) * 5
			details.Tire, details.Traine = r.Modele, tirer(r, cible.Racine, nil, arret, 0)
		else
			details.Tire, details.Traine = cible.Modele, tirer(cible, r.Racine, nil, x.Arret, 0)
		end
	end
	vu(r, "Touche", details)
end

-- Le harpon se plante dans le décor : il y emmène le scorpion, plus haut s'il le faut.
local function accrocher(v: Vol, place: Vector3, normale: Vector3)
	local r = v.Auteur
	local x = Capacites.Harpon
	local ecart = place - r.Racine.Position
	if (ecart * Vector3.new(1, 0, 1)).Magnitude < x.Pres or r.Modele:GetAttribute("Prise") or not outils.Libre(r) then
		rater(v, place, normale)
		return
	end
	vider(r, x.Repos * 0.8)
	local haut = Capacites.lever(ecart.Y, Turbo.Pesanteur)
	local traine = tirer(r, nil, place, x.Accroche, haut)
	vu(r, "Touche", { Genre = "Harpon", Numero = v.Numero, Place = place, Normale = normale, Tire = r.Modele, Traine = traine, Haut = haut })
end

local function avancer(dt: number)
	for i = #vols, 1, -1 do
		local v = vols[i]
		local x = (Capacites :: any)[v.Genre]
		local pas = math.min(x.Vitesse * dt, v.Reste)
		local touche = workspace:Spherecast(v.Position, x.Rayon, v.Vers * pas, outils.Rayon(v.Auteur))
		local fait = if touche then touche.Distance else pas
		outils.Ligne(v.Auteur, v.Position, v.Position + v.Vers * fait, x.Rayon + 0.8)
		v.Position += v.Vers * fait
		v.Reste -= pas
		if touche or v.Reste <= 0 then
			table.remove(vols, i)
			local modele = if touche then touche.Instance:FindFirstAncestorOfClass("Model") else nil
			local cible = if modele then outils.Robots[modele] else nil
			if cible and os.clock() >= cible.Protege then
				toucherRobot(v, cible, (touche :: RaycastResult).Position)
			elseif touche and not cible and v.Genre == "Harpon" then
				outils.Heurter(v.Auteur, touche.Position, 1.6)
				accrocher(v, touche.Position, touche.Normal)
			else
				rater(v, v.Position, if touche then touche.Normal else nil)
			end
		end
	end
end

-- La carapace s'ouvre et rend ce qu'elle a encaissé. `calme` : sans onde (il vient d'être détruit).
local function ouvrir(r: any, calme: boolean?)
	local e = etat(r)
	if e.Fin == 0 then
		return
	end
	local x = Capacites.Carapace
	local stocke = e.Stocke
	e.Fin, e.Stocke = 0, 0
	r.Modele:SetAttribute("Carapace", nil)
	vider(r, x.Repos)
	if calme or not outils.Vivant(r) then
		return
	end
	outils.Garder(r)
	local corps, choc, poussee = Capacites.onde(stocke)
	local ici = r.Racine.Position
	local touches = {}
	outils.Souffler(r, ici, x.Souffle)
	outils.Heurter(r, ici, x.Souffle * 0.6)
	for _, cible in outils.Autour(r, ici, x.Souffle) do
		local ecart = (cible.Racine.Position - ici) * Vector3.new(1, 0, 1)
		local vers = if ecart.Magnitude > 0.5 then ecart.Unit else r.Racine.CFrame.LookVector
		local arrachee, bloque, pousse = outils.Assener(r, cible, "Corps", nil, vers, corps, choc, vers * poussee)
		table.insert(touches, { Cible = cible.Modele, Zone = "Corps", Arrachee = arrachee, Bloque = bloque, Poussee = pousse, Lourd = stocke > 12 })
	end
	vu(r, "Ouvre", { Genre = "Carapace", Part = math.clamp(stocke * x.Rendu / x.RenduMax, 0, 1), Touches = touches })
end

-- Lance la capacité de ce robot vers là où il regarde. Rend vrai si elle part.
local function lancer(r: any, lacet: number, site: number): boolean
	local e = etat(r)
	local maintenant = os.clock()
	local genre = Capacites.de(r.Equipement)
	if e.Fin > 0 then
		if maintenant - e.Ferme >= Capacites.Carapace.Minimum then
			ouvrir(r)
		end
		return false
	end
	if maintenant < e.Retour - 0.1 or r.Taille > 1 or r.Carcasse or not outils.Libre(r) then
		return false
	end
	outils.Proteger(r)
	if genre == "Carapace" then
		local x = Capacites.Carapace
		e.Ferme, e.Fin, e.Stocke = maintenant, maintenant + x.Duree, 0
		r.Salve = nil
		r.Elan = 0
		r.Modele:SetAttribute("Carapace", true)
		r.Modele:SetAttribute("Capacite", "Active")
		outils.Garder(r)
		vu(r, "Ferme", { Genre = genre })
		return true
	end
	local x = (Capacites :: any)[genre]
	local vers = Combat.direction(lacet, math.clamp(site, -1.4, 1.4))
	local tourelle = Combat.tourelle(r.Racine.Position)
	numero += 1
	e.Retour = maintenant + x.Repos -- repris quand il touche ou qu'il se perd
	r.Modele:SetAttribute("Capacite", "Active")
	table.insert(vols, { Auteur = r, Genre = genre :: any, Numero = numero, Position = tourelle, Vers = vers, Reste = x.Portee })
	vu(r, "Part", { Genre = genre, Numero = numero, Depart = tourelle, Vers = vers })
	return true
end

-- Dans sa carapace : presque rien ne passe, et elle garde en mémoire ce qu'elle a reçu. Rend la part des dégâts qui blesse.
function CapaciteService.encaisser(r: any, degats: number): number
	local e = etats[r.Modele]
	if not e or e.Fin == 0 then
		return degats
	end
	e.Stocke += degats
	return degats * Capacites.Carapace.Subit
end

function CapaciteService.ferme(modele: Model): boolean
	local e = etats[modele]
	return e ~= nil and e.Fin > 0
end

-- Vitesse qui lui reste : un filet le ralentit, une carapace le cloue sur place.
function CapaciteService.allure(modele: Model): number
	return if modele:GetAttribute("Carapace") then 0 else (modele:GetAttribute("Entrave") or 1) :: number
end

-- Une chaîne le tire : il va bien plus vite que ses pattes.
function CapaciteService.traine(modele: Model): boolean
	local e = etats[modele]
	return e ~= nil and os.clock() < e.Traine
end

-- Prêt à servir ? (robots IA)
function CapaciteService.pret(modele: Model): boolean
	local e = etats[modele]
	return modele:GetAttribute("Capacite") ~= nil and (not e or (os.clock() >= e.Retour and e.Fin == 0))
end

function CapaciteService.stocke(modele: Model): number
	local e = etats[modele]
	return if e then e.Stocke else 0
end

function CapaciteService.lancer(modele: Model, lacet: number, site: number): boolean
	local r = outils.Robots[modele]
	return r ~= nil and lancer(r, lacet, site)
end

-- Robot neuf : sa capacité est prête. Un géant et une carcasse n'en ont pas.
function CapaciteService.inscrire(r: any)
	r.Modele:SetAttribute("Capacite", if r.Taille > 1 or r.Carcasse then nil else "Pret")
end

-- Il est détruit, ou n'est plus en état : tout s'arrête.
function CapaciteService.arreter(r: any)
	local e = etats[r.Modele]
	if e then
		ouvrir(r, true)
		e.Empetre, e.Traine = 0, 0
	end
	r.Modele:SetAttribute("Entrave", nil)
end

local function veiller()
	local maintenant = os.clock()
	for modele, e in etats do
		local r = outils.Robots[modele]
		if not r then
			continue
		end
		if e.Fin > 0 and maintenant >= e.Fin then
			ouvrir(r)
		end
		if e.Empetre > 0 and maintenant >= e.Empetre then
			e.Empetre = 0
			modele:SetAttribute("Entrave", nil)
		end
		if modele:GetAttribute("Capacite") == "Vide" and maintenant >= e.Retour then
			modele:SetAttribute("Capacite", "Pret")
		end
	end
end

function CapaciteService.demarrer(o: Outils)
	outils = o
	evenement = Instance.new("RemoteEvent")
	evenement.Name = "CapaciteVue"
	evenement.Parent = ReplicatedStorage
	local demande = Instance.new("RemoteEvent")
	demande.Name = "Capacite"
	demande.Parent = ReplicatedStorage
	demande.OnServerEvent:Connect(function(joueur: Player, lacet: any, site: any)
		local r = if joueur:IsDescendantOf(Players) then outils.De(joueur) else nil
		local function angle(x: any): boolean
			return typeof(x) == "number" and x == x and math.abs(x) < 10
		end
		if r and angle(lacet) and angle(site) then
			lancer(r, lacet, site)
		end
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		avancer(dt)
		veiller()
	end)
end

return CapaciteService

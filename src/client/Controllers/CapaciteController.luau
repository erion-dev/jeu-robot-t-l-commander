--!strict
-- Ce qu'on voit des capacités (Robots/Capacites) : le filet qui s'ouvre en vol et enveloppe sa proie, le harpon et sa chaîne, la carapace
-- qui claque et l'onde qu'elle rend. Le serveur (CapaciteService) dit ce qui se passe par `CapaciteVue` ; CombatController montre ce qui
-- touche le joueur lui-même. Les volets et les queues bougent dans AnimationController.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Assets = require(ReplicatedStorage.Shared.Assets)
local Capacites = require(ReplicatedStorage.Shared.Robots.Capacites)
local Modifs = require(ReplicatedStorage.Shared.Robots.Modifs)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local AnimationController = require(script.Parent.AnimationController)
local EffetsController = require(script.Parent.EffetsController)
local SonController = require(script.Parent.SonController)

local CapaciteController = {}

local O = EffetsController.Outils
local HAUT = Vector3.yAxis
local LEGER = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local ACIER, CORDE = Color3.fromRGB(74, 80, 92), Color3.fromRGB(176, 186, 200)
local ORANGE = Color3.fromRGB(255, 128, 34)
local NOEUDS = 8 -- autour du filet
local COURBE = 0.09 -- secondes pour s'ouvrir

type Filet = { Base: Part, Noeuds: { Attachment }, Milieu: { Attachment }, Centre: Attachment, Cordes: { Beam }, Tour: number }
type Vol = { Genre: string, Auteur: Model, Position: Vector3, Vers: Vector3, Reste: number, Debut: number, Filet: Filet?, Dards: { Part }, Chaines: { Beam }, Attaches: { Attachment } }
type Prison = { Cible: Model, Filet: Filet, Fin: number, Debut: number, Taille: number }
type Lien = { Auteur: Model, Cible: BasePart?, Point: Vector3, Fin: number, Dards: { Part }, Chaines: { Beam }, Attaches: { Attachment }, Lache: boolean }

local vols: { [string]: Vol } = {}
local prisons: { Prison } = {}
local liens: { Lien } = {}
local dossier: Folder

local function teinte(modele: Model): Color3
	return Modifs.laser(Modifs.lire(modele:GetAttribute("Equipement")))
end

local function corde(a: Attachment, b: Attachment, large: number, couleur: Color3, parent: Instance): Beam
	local c = Instance.new("Beam")
	c.Attachment0, c.Attachment1 = a, b
	c.Width0, c.Width1 = large, large
	c.Color = ColorSequence.new(couleur)
	c.LightInfluence, c.LightEmission = 0.6, 0.1
	c.FaceCamera = true
	c.Segments = 1
	c.Parent = parent
	return c
end

-- Le filet : un centre, deux couronnes de nœuds et les cordes entre eux. `poser` le met en forme.
local function tisser(couleur: Color3, k: number): Filet
	local base = Instance.new("Part")
	base.Name = "Filet"
	base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.CastShadow = true, false, false, false, false
	base.Transparency = 1
	base.Size = Vector3.one * 0.2
	base.Parent = dossier
	local function attache(): Attachment
		local a = Instance.new("Attachment")
		a.Parent = base
		return a
	end
	local f: Filet = { Base = base, Noeuds = {}, Milieu = {}, Centre = attache(), Cordes = {}, Tour = 0 }
	for i = 1, NOEUDS do
		f.Noeuds[i], f.Milieu[i] = attache(), attache()
		local poids = O.emetteur(f.Noeuds[i], { Texture = "Halo", Couleur = couleur, Taille = { 0.7 * k, 0.5 * k }, Transparence = { 0.1, 0.4 }, Vie = { 0.12, 0.12 }, Debit = if LEGER then 10 else 24 })
		poids.LockedToPart = true
		poids.Enabled = true
	end
	local large = 0.11 * k
	for i = 1, NOEUDS do
		local suivant = i % NOEUDS + 1
		table.insert(f.Cordes, corde(f.Centre, f.Milieu[i], large, CORDE, base))
		table.insert(f.Cordes, corde(f.Milieu[i], f.Noeuds[i], large, CORDE, base))
		table.insert(f.Cordes, corde(f.Milieu[i], f.Milieu[suivant], large, CORDE, base))
		table.insert(f.Cordes, corde(f.Noeuds[i], f.Noeuds[suivant], large * 1.3, couleur, base))
	end
	return f
end

-- En vol : à plat, face à sa course, il s'ouvre et ondule. `part` : ouvert, de 0 à 1.
local function deployer(f: Filet, cf: CFrame, part: number, k: number)
	f.Base.CFrame = cf * CFrame.Angles(0, 0, f.Tour)
	local r = (0.4 + 2.7 * part) * k
	for i = 1, NOEUDS do
		local a = i * 2 * math.pi / NOEUDS
		local vague = 0.25 * k * math.sin(os.clock() * 22 + i * 1.7) * part
		f.Noeuds[i].Position = Vector3.new(math.cos(a) * r, math.sin(a) * r, 0.9 * part * k + vague) -- le bord traîne derrière le centre
		f.Milieu[i].Position = Vector3.new(math.cos(a) * r * 0.52, math.sin(a) * r * 0.52, 0.3 * part * k)
	end
end

-- Sur sa proie : une cloche, resserrée en bas, qui tire à chaque mouvement. `serre` : 0 encore ouverte, 1 serrée.
local function envelopper(f: Filet, corps: CFrame, serre: number, k: number)
	f.Base.CFrame = corps
	f.Centre.Position = HAUT * 5.6 * k
	for i = 1, NOEUDS do
		local a = (i + 0.5) * 2 * math.pi / NOEUDS
		local vers = Vector3.new(math.cos(a), 0, math.sin(a))
		local tremble = 0.12 * math.sin(os.clock() * 17 + i * 2.3)
		f.Milieu[i].Position = (vers * (4.4 - 0.7 * serre + tremble) + HAUT * 3.4) * k
		f.Noeuds[i].Position = (vers * (6.4 - 1.5 * serre + tremble) - HAUT * (0.4 + 2 * serre)) * k
	end
end

local function dechirer(f: Filet, position: Vector3)
	for _, c in f.Cordes do
		c.Enabled = false
	end
	for i, n in f.Noeuds do
		if i % 2 == 0 or not LEGER then
			O.etincelles(O.support(n.WorldPosition, 0.6), 2, CORDE, 80)
		end
	end
	Debris:AddItem(f.Base, 0.1)
	SonController.jouer("FiletRompt", O.support(position, 1.5))
end

-- ---- Harpon

-- D'où partent les deux chaînes : le dard de chaque queue, sinon le corps.
local function dards(modele: Model): { Vector3 }
	local liste = AnimationController.dards(modele)
	local r = modele.PrimaryPart
	if #liste == 0 and r then
		return { r.Position + HAUT * 5, r.Position + HAUT * 5 }
	end
	return liste
end

local function ferrer(auteur: Model): ({ Part }, { Beam }, { Attachment })
	local parts, chaines, attaches = {}, {}, {}
	for i, ici in dards(auteur) do
		local pointe = Instance.new("Part")
		pointe.Name = "Dard"
		pointe.Anchored, pointe.CanCollide, pointe.CanQuery, pointe.CanTouch, pointe.CastShadow = true, false, false, false, false
		pointe.Size = Vector3.new(0.34, 0.34, 1.7)
		pointe.Material, pointe.Color = Enum.Material.Metal, ACIER
		pointe.Position = ici
		pointe.Parent = dossier
		local fer = Instance.new("SpecialMesh") -- effilé : une sphère très allongée
		fer.MeshType = Enum.MeshType.Sphere
		fer.Scale = Vector3.new(1, 1, 1.25)
		fer.Parent = pointe
		local avant, arriere, depart = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Attachment")
		avant.Position, arriere.Position = Vector3.new(0, 0, -0.9), Vector3.new(0, 0, 0.8)
		avant.Parent, arriere.Parent = pointe, pointe
		local ancre = O.support(ici, 4)
		depart.Parent = ancre
		local chaine = corde(depart, arriere, 0.42, Color3.fromRGB(150, 156, 168), pointe)
		chaine.Texture = `rbxassetid://{Assets.Effets.Chaine}`
		chaine.TextureMode, chaine.TextureLength = Enum.TextureMode.Wrap, 0.84
		O.emetteur(avant, { Texture = "Halo", Couleur = teinte(auteur), Taille = { 1, 1 }, Transparence = { 0.2, 0.2 }, Vie = { 0.1, 0.1 }, Debit = 20 }).Enabled = true
		parts[i], chaines[i], attaches[i] = pointe, chaine, depart
	end
	return parts, chaines, attaches
end

local function suivreQueues(auteur: Model, attaches: { Attachment })
	for i, ici in dards(auteur) do
		if attaches[i] then
			(attaches[i].Parent :: BasePart).Position = ici
		end
	end
end

local function planter(parts: { Part }, place: Vector3, vers: Vector3)
	local cote = vers:Cross(HAUT)
	cote = if cote.Magnitude > 1e-3 then cote.Unit else Vector3.xAxis
	for i, p in parts do
		p.CFrame = CFrame.lookAlong(place + cote * (if i == 1 then 0.8 else -0.8), vers)
	end
end

local function lacher(l: { Dards: { Part }, Attaches: { Attachment } })
	for _, p in l.Dards do
		p:Destroy()
	end
	for _, a in l.Attaches do
		(a.Parent :: Instance):Destroy()
	end
end

-- ---- Ce que dit le serveur

local function finir(cle: string): Vol?
	local v = vols[cle]
	vols[cle] = nil
	return v
end

local function partir(modele: Model, d: any)
	local v: Vol = {
		Genre = d.Genre, Auteur = modele, Position = d.Depart, Vers = d.Vers, Reste = (Capacites :: any)[d.Genre].Portee, Debut = os.clock(),
		Filet = nil, Dards = {}, Chaines = {}, Attaches = {},
	}
	local bouche = O.support(d.Depart + d.Vers * 2, 1.5)
	if d.Genre == "Filet" then
		v.Filet = tisser(teinte(modele), 1)
		O.anneau(d.Depart + d.Vers * 2, d.Vers, 6, 0.22, CORDE, "Souffle")
		O.eclair(bouche, 12, 0.08, teinte(modele))
		SonController.jouer("Filet", bouche)
	else
		AnimationController.piquer(modele)
		v.Dards, v.Chaines, v.Attaches = ferrer(modele)
		for _, ici in dards(modele) do
			O.anneau(ici, d.Vers, 3.2, 0.2, CORDE, "Souffle")
		end
		SonController.jouer("Harpon", bouche)
	end
	vols[`{modele.Name}/{d.Numero}`] = v
end

local function rater(modele: Model, d: any)
	local v = finir(`{modele.Name}/{d.Numero}`)
	if not v then
		return
	end
	if v.Filet then
		dechirer(v.Filet, d.Place)
	else
		O.etincelles(O.support(d.Place, 0.8), 6, nil, 60)
		SonController.jouer("HarponRetour", O.support(d.Place, 1.5))
		table.insert(liens, { Auteur = modele, Cible = nil, Point = d.Place, Fin = os.clock(), Dards = v.Dards, Chaines = v.Chaines, Attaches = v.Attaches, Lache = false })
	end
end

local function toucher(modele: Model, d: any)
	local v = finir(`{modele.Name}/{d.Numero}`)
	local cible: Model? = d.Cible
	local r = if cible then cible.PrimaryPart else nil
	if d.Genre == "Filet" then
		if v and v.Filet then
			if cible and r and d.Duree then
				local k = Taille.de(cible)
				for i = #prisons, 1, -1 do -- un seul filet à la fois sur lui
					if prisons[i].Cible == cible then
						prisons[i].Filet.Base:Destroy()
						table.remove(prisons, i)
					end
				end
				table.insert(prisons, { Cible = cible, Filet = v.Filet, Debut = os.clock(), Fin = os.clock() + d.Duree, Taille = k })
				O.crepiter(r.Position + HAUT * 2 * k, 4.5 * k, 0.35, teinte(modele))
				SonController.jouer("FiletPrend", r)
			else
				dechirer(v.Filet, d.Place)
			end
		end
		return
	end
	local ici = O.support(d.Place, 2)
	O.eclair(ici, 16, 0.09, ORANGE)
	O.etincelles(ici, if LEGER then 6 else 14, nil, 60)
	O.eclats(d.Place, d.Normale or -(if v then v.Vers else HAUT), if LEGER then 1 else 3)
	O.secousse(d.Place, 0.3)
	SonController.jouer("HarponPrend", ici)
	if v then
		planter(v.Dards, d.Place, v.Vers)
		table.insert(liens, { Auteur = modele, Cible = r, Point = d.Place, Fin = os.clock() + (if d.Tire then (d.Traine :: any).Reste else 0.15), Dards = v.Dards, Chaines = v.Chaines, Attaches = v.Attaches, Lache = false })
	end
end

local function fermer(modele: Model)
	local r = modele.PrimaryPart
	if r then
		local k = Taille.de(modele)
		O.anneau(r.Position - HAUT * 2 * k, HAUT, 11 * k, 0.28, CORDE, "Souffle")
		O.etincelles(O.support(r.Position + HAUT * 3 * k, 1), if LEGER then 6 else 12, nil, 90)
		EffetsController.poussiere(O.support(r.Position - HAUT * 2.6 * k, 1.5), 1.6):Emit(if LEGER then 3 else 7)
		SonController.jouer("CarapaceFerme", r)
	end
end

local function ouvrir(modele: Model, d: any)
	local r = modele.PrimaryPart
	if not r then
		return
	end
	local part: number = d.Part
	local couleur = Color3.fromRGB(255, 196, 120):Lerp(teinte(modele), 0.35)
	local sol = r.Position - HAUT * 2.8
	O.anneau(sol, HAUT, Capacites.Carapace.Souffle * 2, 0.4, couleur, "Souffle", true)
	O.anneau(sol + HAUT * 0.4, HAUT, Capacites.Carapace.Souffle * 1.5, 0.5, ORANGE, nil, true)
	local ici = O.support(r.Position + HAUT, 2)
	O.eclair(ici, 22 + 14 * part, 0.12, couleur)
	O.eclat(ici, 5 + 5 * part, couleur, 0.16)
	EffetsController.poussiere(O.support(sol, 2), 2.2):Emit(if LEGER then 5 else 10 + math.floor(8 * part))
	if part > 0.25 then
		O.crepiter(r.Position + HAUT * 2, 5 + 4 * part, 0.4 + 0.3 * part, couleur)
		O.eclats(sol + HAUT, HAUT, if LEGER then 2 else 4)
	end
	O.secousse(r.Position, 0.35 + 0.5 * part)
	SonController.jouer("CarapaceOuvre", r, 1.1 - 0.2 * part, 0.7 + 0.3 * part)
end

local function avancer(dt: number)
	local maintenant = os.clock()
	for cle, v in vols do
		local x = (Capacites :: any)[v.Genre]
		local pas = math.min(x.Vitesse * dt, v.Reste)
		v.Position += v.Vers * pas
		v.Reste -= pas
		if maintenant - v.Debut > 1.5 or not v.Auteur.Parent then
			vols[cle] = nil -- le serveur n'a rien dit : on range
			if v.Filet then
				v.Filet.Base:Destroy()
			end
			lacher(v)
		elseif v.Filet then
			v.Filet.Tour += dt * 5
			deployer(v.Filet, CFrame.lookAlong(v.Position, v.Vers), math.clamp((maintenant - v.Debut) / COURBE, 0, 1) ^ 0.6, 1)
		else
			planter(v.Dards, v.Position, v.Vers)
			suivreQueues(v.Auteur, v.Attaches)
		end
	end
	for i = #prisons, 1, -1 do
		local p = prisons[i]
		local r = p.Cible.PrimaryPart
		if not r or maintenant > p.Fin or not p.Cible:GetAttribute("Entrave") and maintenant > p.Debut + 0.4 or p.Cible:GetAttribute("Detruit") then
			table.remove(prisons, i)
			dechirer(p.Filet, p.Filet.Base.Position)
		else
			envelopper(p.Filet, r.CFrame, math.clamp((maintenant - p.Debut) / 0.18, 0, 1), p.Taille)
		end
	end
	for i = #liens, 1, -1 do
		local l = liens[i]
		local a = l.Auteur.PrimaryPart
		if l.Cible and l.Cible.Parent then
			l.Point = l.Cible.Position + HAUT * 1.5
		end
		if not a then
			table.remove(liens, i)
			lacher(l)
			continue
		end
		suivreQueues(l.Auteur, l.Attaches)
		local ecart = l.Point - a.Position
		if not l.Lache and (maintenant > l.Fin or (ecart * Vector3.new(1, 0, 1)).Magnitude < Capacites.Harpon.Arret + 1.5) then
			l.Lache, l.Cible = true, nil -- la chaîne se décroche et revient dans les queues
		end
		if l.Lache then
			local retour = dards(l.Auteur)[1] - l.Point
			if retour.Magnitude < 3 or maintenant > l.Fin + 1.2 then
				table.remove(liens, i)
				lacher(l)
				continue
			end
			l.Point += retour.Unit * math.min(150 * dt, retour.Magnitude)
		end
		planter(l.Dards, l.Point, if ecart.Magnitude > 0.1 then ecart.Unit else HAUT)
	end
end

function CapaciteController.demarrer()
	dossier = Instance.new("Folder")
	dossier.Name = "Capacites"
	dossier.Parent = workspace
	local etapes: { [string]: (Model, any) -> () } = { Part = partir, Touche = toucher, Rate = rater, Ferme = fermer, Ouvre = ouvrir }
	;(ReplicatedStorage:WaitForChild("CapaciteVue") :: RemoteEvent).OnClientEvent:Connect(function(modele: Model?, etape: string, d: any)
		if modele and etapes[etape] then
			etapes[etape](modele, d)
		end
	end)
	RunService:BindToRenderStep("Capacites", Enum.RenderPriority.Camera.Value + 4, avancer)
end

return CapaciteController

--!strict
-- Dessine les pattes arrachées, les robots détruits, les armes et les grenades d'après les fiches de workspace.Membres (voir
-- MembreService) : dans une pince, en vol ou au sol. AnimationController donne la place de celles qui sont tenues et déplace tout en une fois.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Robots = ReplicatedStorage.Shared.Robots
local Armes = require(Robots.Armes)
local Combat = require(Robots.Combat)
local Epave = require(Robots.Epave)
local Fiche = require(Robots.ArachnideFiche)
local Membre = require(Robots.Membre)
local Taille = require(Robots.Taille)
local EffetsController = require(script.Parent.EffetsController)
local Modeles = require(script.Parent.Modeles)
local RobotPieces = require(script.Parent.RobotPieces)
local SonController = require(script.Parent.SonController)

local MembreController = {}

-- `Cle` et `Locale` : segment du robot dont vient cette pièce d'épave, et sa place dedans.
type Piece = { Part: BasePart, Place: CFrame, Cle: string?, Locale: CFrame? }
type Adieu = { Reperes: { [string]: CFrame }, Quand: number }
type Vue = {
	Pieces: { Piece },
	Lumiere: BasePart?, -- partie lumineuse d'une arme ou d'une grenade
	Dossier: Model,
	Ruban: BasePart,
	Genre: string,
	Neuve: boolean, -- arme tombée du ciel qui n'a pas encore touché le sol
	Balise: EffetsController.Balise?, -- lumière d'une arme à ramasser ou d'une grenade
	Etat: string,
	Debut: number, -- début de vol connu : un rebond en commence un autre
	Ancienne: CFrame?, -- place au dernier changement, pour enchaîner sans saut
	Depuis: number,
	Place: CFrame?,
	Nee: number,
	Adieu: Adieu?, -- dernière pose du robot dont c'est l'épave
	Vole: Vector3?, -- où elle en est de son vol
	Arret: CFrame?, -- un mur ou le sol l'arrête ici, en attendant le verdict du serveur
}

local PASSAGE = 0.14 -- secondes pour passer d'un état à l'autre
local segments = Membre.segments(Fiche)
local vues: { [Instance]: Vue } = {}
local contour: Highlight
local arene = RaycastParams.new()
arene.FilterType = Enum.RaycastFilterType.Include

-- Dernière pose des robots qui viennent d'être détruits, par nom : leur épave part de là.
local adieux: { [string]: Adieu } = {}
function MembreController.quitter(nom: string, reperes: { [string]: CFrame })
	adieux[nom] = { Reperes = reperes, Quand = os.clock() }
end

-- Les restes d'un géant : la place d'une pièce, agrandie comme elle.
local function agrandir(place: CFrame, k: number): CFrame
	return if k == 1 then place else place.Rotation + place.Position * k
end

-- Robot détruit : ses pièces dans la pose de l'épave, lumières éteintes.
local function monterEpave(fiche: Instance, dossier: Instance): { Piece }?
	local source = RobotPieces.source("Arachnide", Taille.de(fiche) > 1)
	if not (source and fiche.Parent) then
		return nil
	end
	local k = Taille.de(fiche)
	local pattes = (fiche:GetAttribute("Pattes") or "99999999") :: string
	local assemblage = RobotPieces.assembler(dossier, source, "Arachnide", RobotPieces.habit(fiche), pattes)
	local pose: any = Epave.pose(pattes)
	RobotPieces.sortir(assemblage.Rails, pose.Sortie)
	for _, piece in assemblage.Pieces do
		RobotPieces.balancer(piece, -0.75, if piece.Queue then piece.Queue.Cote * 0.35 else 0) -- les queues du scorpion pendent
	end
	RobotPieces.grossir(assemblage.Pieces, k)
	local pieces = {}
	for _, piece in assemblage.Pieces do
		local part = piece.Part
		if part.Material == Enum.Material.Neon then
			part.Material = Enum.Material.Metal
			part.Color = Color3.fromRGB(46, 30, 24)
		end
		part.CFrame = CFrame.new(0, -100, 0)
		local segment = if piece.Patte then pose.Pattes[piece.Patte][piece.Segment] else pose[piece.Segment]
		table.insert(pieces, { Part = part, Place = agrandir(segment * piece.Place, k), Cle = piece.Segment .. (piece.Patte or ""), Locale = agrandir(piece.Place, k) })
		if part.Name == "Corps_Coque" then
			EffetsController.agoniser(part)
		end
	end
	return pieces
end

-- Brisé : il disparaît tout de suite, là où le serveur l'a vu. Une épave explose en morceaux.
local function casser(fiche: Instance)
	local vue = vues[fiche]
	if not vue then
		return
	end
	vues[fiche] = nil
	if contour.Adornee == vue.Dossier then
		MembreController.designer(nil)
	end
	local place = vue.Place
	if place then
		local lieu = (fiche:GetAttribute("Lieu") or place.Position) :: Vector3
		if vue.Genre == "Epave" then
			local parts = {}
			for _, piece in vue.Pieces do
				piece.Part.CFrame += lieu - place.Position
				table.insert(parts, piece.Part)
			end
			EffetsController.eclater(lieu, parts)
		else
			EffetsController.briser(lieu)
		end
	end
	vue.Dossier:Destroy()
end

local function dessiner(fiche: Instance)
	local genre = (fiche:GetAttribute("Genre") or "Patte") :: string
	local arme = Armes.Liste[genre]
	if not arme then
		return
	end
	local dossier = Instance.new("Model") -- un Highlight entoure un Model, pas un Folder
	dossier.Name = "Membre"
	local pieces: { Piece } = {}
	local lumiere: BasePart?
	if genre == "Epave" then
		local montees = monterEpave(fiche, dossier)
		if not montees then
			return
		end
		pieces = montees
	else
		local cote = fiche:GetAttribute("Cote") :: string?
		local source = if cote then RobotPieces.source("Arachnide") else Modeles.attendre("Armes", 120)
		if not (source and fiche.Parent) then
			return
		end
		if cote then
			local membre: { RobotPieces.Piece } = {}
			RobotPieces.membre(dossier, source, cote, nil, fiche:GetAttribute("Outil") :: string?, RobotPieces.habit(fiche), membre)
			local k = Taille.de(fiche)
			RobotPieces.grossir(membre, k)
			for _, p in membre do
				p.Part.CFrame = CFrame.new(0, -100, 0)
				table.insert(pieces, { Part = p.Part, Place = agrandir(segments[p.Segment] * p.Place, k) })
			end
		end
		for _, piece in if cote then {} else source:GetChildren() do
			if piece:GetAttribute("Segment") == genre then
				local copie = piece:Clone() :: BasePart
				copie.CFrame = CFrame.new(0, -100, 0)
				copie.Parent = dossier
				if copie.Material == Enum.Material.Neon then
					lumiere = copie
					EffetsController.animer(copie, genre, arme.Couleur)
				end
				table.insert(pieces, { Part = copie, Place = piece:GetAttribute("Place") :: CFrame })
			end
		end
	end
	local tombee = table.find(Armes.AuSol, genre) ~= nil
	local ruban = EffetsController.ruban(dossier, CFrame.new(0, -100, 0), math.huge, if tombee then arme.Couleur else nil, arme.Lame)
	;(ruban:FindFirstChildOfClass("Trail") :: Trail).Enabled = false
	dossier.Parent = workspace:WaitForChild("Visuels")
	vues[fiche] = {
		Pieces = pieces,
		Lumiere = lumiere,
		Dossier = dossier,
		Ruban = ruban,
		Genre = genre,
		Neuve = tombee,
		Balise = if tombee or genre == "Grenade" then EffetsController.balise(dossier, arme.Couleur, tombee) else nil,
		Etat = "",
		Debut = 0,
		Ancienne = nil,
		Depuis = 0,
		Place = nil,
		Nee = os.clock(),
		Adieu = nil,
		Vole = nil,
		Arret = nil,
	}
	fiche:GetAttributeChangedSignal("Casse"):Connect(function()
		casser(fiche)
	end)
end

function MembreController.genre(fiche: Instance): string
	return (fiche:GetAttribute("Genre") or "Patte") :: string
end

-- Ce que porte cette fiche : patte ou arme.
function MembreController.arme(fiche: Instance): Armes.Arme
	return Armes.Liste[MembreController.genre(fiche)]
end

-- Une grenade va sauter trop près de ce point.
function MembreController.danger(moi: Vector3, sauf: string): boolean
	for fiche, vue in vues do
		if vue.Genre == "Grenade" and vue.Place and fiche:GetAttribute("Lanceur") ~= sauf and (vue.Place.Position - moi).Magnitude < Combat.Grenade.Rayon then
			return true
		end
	end
	return false
end

-- Une grenade est collée sur ce robot.
function MembreController.colleeSur(racine: BasePart): boolean
	for fiche, vue in vues do
		local cible = if vue.Etat == "Colle" then fiche:FindFirstChild("Cible") :: ObjectValue? else nil
		if cible and cible.Value == racine then
			return true
		end
	end
	return false
end

-- Patte que tient ce robot.
function MembreController.porte(modele: Model): Instance?
	for fiche in vues do
		if fiche:GetAttribute("Etat") == "Main" and fiche:GetAttribute("Porteur") == modele.Name then
			return fiche
		end
	end
	return nil
end

-- Patte au sol que la pince toucherait.
function MembreController.proche(moi: Vector3, lacet: number): Instance?
	local choix, record = nil, Combat.RayonRamasser
	for fiche, vue in vues do
		if vue.Place and fiche:GetAttribute("Etat") == "Sol" and math.abs(vue.Place.Position.Y - moi.Y) < 7 and Taille.de(fiche) == 1 then
			local ecart = Combat.ecartPince(moi, lacet, vue.Place.Position) - (if vue.Genre == "Epave" then Membre.Epave.Large else 0)
			if ecart < record then
				choix, record = fiche, ecart
			end
		end
	end
	return choix
end

-- Une patte au sol qu'on pourrait se remettre d'ici.
function MembreController.patteAutour(moi: Vector3): boolean
	for fiche, vue in vues do
		if vue.Genre == "Patte" and vue.Place and Taille.de(fiche) == 1 and fiche:GetAttribute("Etat") == "Sol" and (vue.Place.Position - moi).Magnitude < Combat.Remise.Portee then
			return true
		end
	end
	return false
end

-- L'épave au sol la plus proche de ce point, et sa distance. `sauf` : pas celle du robot de ce nom.
function MembreController.epave(moi: Vector3, sauf: string?): (Instance?, number)
	local choix: Instance?, record = nil, math.huge
	for fiche, vue in vues do
		if vue.Genre == "Epave" and vue.Place and Taille.de(fiche) == 1 and fiche:GetAttribute("Etat") == "Sol" and not (sauf and fiche:GetAttribute("Robot") == sauf) then
			local loin = (vue.Place.Position - moi).Magnitude
			if loin < record then
				choix, record = fiche, loin
			end
		end
	end
	return choix, record
end

-- Entoure la patte qu'on peut ramasser, ou l'épave où monter ; nil : aucune.
function MembreController.designer(fiche: Instance?)
	local vue = if fiche then vues[fiche] else nil
	local dossier = if vue then vue.Dossier else nil
	contour.Enabled = dossier ~= nil
	contour.Adornee = dossier
end

-- Orientation d'un objet en vol.
local function tourner(fiche: Instance, vue: Vue, position: Vector3, v: Vector3, vitesse: Vector3, t: number): CFrame
	if vue.Genre == "Epave" then
		-- Trop lourde pour vriller : elle culbute.
		local cap2 = math.atan2(-vitesse.X, -vitesse.Z)
		return CFrame.new(position) * CFrame.Angles(0, cap2, 0) * CFrame.Angles(if fiche:GetAttribute("Lance") then -t * 5 else -t * 1.8, 0, t * 0.7)
	end
	if fiche:GetAttribute("Lance") then
		return CFrame.lookAlong(position, v) * CFrame.Angles(0, 0, t * 14) -- comme un javelot qui vrille
	end
	local cap = math.atan2(-vitesse.X, -vitesse.Z)
	return CFrame.new(position) * CFrame.Angles(0, cap, 0) * CFrame.Angles(-t * 6, 0, t * 2)
end

local function placeDe(fiche: Instance, vue: Vue, etat: string, mains: { [string]: CFrame }): CFrame?
	if etat == "Main" then
		return mains[(fiche:GetAttribute("Porteur") or "") :: string] or vue.Place
	elseif etat == "Sol" then
		local place = fiche:GetAttribute("Place") :: CFrame?
		if place and table.find(Armes.AuSol, vue.Genre) then
			-- Une arme flotte debout et tourne : on la voit de loin.
			local t = os.clock()
			return CFrame.new(place.Position + Vector3.new(0, 6.2 + 0.35 * math.sin(t * 2), 0)) * CFrame.Angles(0, t * 1.2, 0) * CFrame.Angles(math.pi / 2 - 0.2, 0, 0)
		end
		return place
	elseif etat == "Colle" then
		local place = fiche:GetAttribute("Place") :: CFrame?
		local cible = fiche:FindFirstChild("Cible") :: ObjectValue?
		local racine = if cible then cible.Value :: BasePart? else nil
		return if racine and place then racine.CFrame * place else place
	end
	local depart, vitesse = fiche:GetAttribute("Depart") :: Vector3?, fiche:GetAttribute("Vitesse") :: Vector3?
	if not (depart and vitesse) then
		return vue.Place
	end
	if vue.Arret then
		return vue.Arret
	end
	local t = math.max(workspace:GetServerTimeNow() - vue.Debut, 0)
	local position, v = Membre.vol(depart, vitesse, t)
	local avant = vue.Vole or depart
	local mur = if (position - avant).Magnitude > 0.01 then workspace:Spherecast(avant, if vue.Genre == "Epave" then Membre.Epave.Rayon else Membre.Rayon, position - avant, arene) else nil
	if mur then
		position = avant + (position - avant).Unit * mur.Distance
	end
	vue.Vole = position
	local place = tourner(fiche, vue, position, v, vitesse, t)
	if mur then
		vue.Arret = place
	end
	return place
end

-- `mains` : place de la patte tenue par chaque robot, par nom. Ajoute à `parts` et `places` ce qu'il faut déplacer.
function MembreController.avancer(parts: { BasePart }, places: { CFrame }, mains: { [string]: CFrame }, frappe: { [string]: boolean })
	local maintenant = os.clock()
	for fiche, vue in vues do
		local etat = (fiche:GetAttribute("Etat") or "Sol") :: string
		local debut = (fiche:GetAttribute("Debut") or 0) :: number
		if etat ~= vue.Etat or (etat == "Vol" and debut ~= vue.Debut) then
			if vue.Place and etat == "Vol" and fiche:GetAttribute("Lance") then
				SonController.jouer("Fauche", vue.Ruban, 0.9, 1.2)
			elseif vue.Place and etat == "Colle" then
				EffetsController.coller(vue.Place.Position)
			elseif vue.Place and vue.Neuve and etat ~= "Main" then
				vue.Neuve = false
				EffetsController.arrivee(vue.Place.Position, Armes.Liste[vue.Genre].Couleur)
			elseif vue.Place and vue.Genre == "Epave" and vue.Etat == "Vol" and etat ~= "Main" then
				EffetsController.ecroulement(vue.Place.Position)
			elseif vue.Place and (etat == "Sol" or vue.Etat == "Vol") then
				EffetsController.choc(vue.Place.Position)
			end
			vue.Etat, vue.Debut, vue.Ancienne, vue.Depuis = etat, debut, vue.Place, maintenant
			vue.Vole, vue.Arret = nil, nil
		end
		local place = placeDe(fiche, vue, etat, mains)
		-- L'épave prend la suite du robot, là où il s'est arrêté. Tant qu'il est encore debout à l'écran, rien à montrer.
		local attend = false
		if vue.Genre == "Epave" and not vue.Adieu and maintenant - vue.Nee < 0.4 then
			local nom = (fiche:GetAttribute("Robot") or "") :: string
			local adieu = adieux[nom]
			if adieu and maintenant - adieu.Quand < 1 then
				vue.Adieu, adieux[nom] = adieu, nil
			else
				attend = true
			end
		end
		if place and not attend then
			local ancienne = vue.Ancienne
			if ancienne then
				local x = math.clamp((maintenant - vue.Depuis) / (if vue.Genre == "Epave" then 0.28 else PASSAGE), 0, 1)
				place = ancienne:Lerp(place, x * x * (3 - 2 * x))
				if x >= 1 then
					vue.Ancienne = nil
				end
			end
			vue.Place = place
			-- Robot qui vient d'être détruit : chaque pièce glisse de sa dernière pose à celle de l'épave.
			local adieu = vue.Adieu
			local passe = if adieu then math.clamp((maintenant - adieu.Quand) / 0.5, 0, 1) else 1
			passe = passe * passe * (3 - 2 * passe)
			for _, piece in vue.Pieces do
				table.insert(parts, piece.Part)
				local but = place * piece.Place
				local avant = if adieu and passe < 1 and piece.Cle then adieu.Reperes[piece.Cle] else nil
				table.insert(places, if avant and piece.Locale then (avant * piece.Locale):Lerp(but, passe) else but)
			end
			local trace = vue.Ruban:FindFirstChildOfClass("Trail")
			if trace then
				trace.Enabled = (etat == "Vol" and fiche:GetAttribute("Lance") == true)
					or (etat == "Main" and frappe[(fiche:GetAttribute("Porteur") or "") :: string] == true)
			end
			table.insert(parts, vue.Ruban)
			table.insert(places, place * CFrame.new(0, 0, Armes.Liste[vue.Genre].Bout))
			if vue.Balise then
				local sol = fiche:GetAttribute("Place") :: CFrame?
				EffetsController.baliser(vue.Balise, place.Position, if etat == "Sol" and sol then sol.Position else nil)
				if vue.Genre == "Grenade" and vue.Lumiere then
					-- Elle clignote de plus en plus vite.
					local reste = ((fiche:GetAttribute("Saute") or math.huge) :: number) - workspace:GetServerTimeNow()
					local allumee = EffetsController.clignoter(vue.Balise, math.clamp(1 - reste / Combat.Grenade.Colle, 0, 1))
					vue.Lumiere.Color = if allumee then Color3.fromRGB(255, 240, 225) else Armes.Liste.Grenade.Couleur
				end
			end
		end
	end
end

function MembreController.demarrer()
	contour = Instance.new("Highlight")
	contour.FillColor = Color3.fromRGB(255, 122, 24)
	contour.FillTransparency = 0.6
	contour.OutlineColor = Color3.new(1, 1, 1)
	contour.Enabled = false
	contour.Parent = workspace
	task.spawn(function()
		arene.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
		local dossier = workspace:WaitForChild("Membres")
		dossier.ChildAdded:Connect(dessiner)
		dossier.ChildRemoved:Connect(function(fiche)
			local vue = vues[fiche]
			if vue then
				vues[fiche] = nil
				if contour.Adornee == vue.Dossier then
					MembreController.designer(nil)
				end
				if vue.Place and vue.Genre == "Epave" then
					EffetsController.dissiper(vue.Place.Position)
				end
				vue.Dossier:Destroy()
			end
		end)
		for _, fiche in dossier:GetChildren() do
			task.spawn(dessiner, fiche)
		end
	end)
end

return MembreController

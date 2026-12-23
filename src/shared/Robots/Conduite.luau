--!strict
-- Fait avancer la racine d'un robot : même code pour un joueur (sur son écran) et pour l'IA (serveur).

local Murs = require(script.Parent.Parent.Cartes.Murs)
local Reglages = require(script.Parent.Arachnide)
local Combat = require(script.Parent.Combat)
local Equilibre = require(script.Parent.Equilibre)
local Modifs = require(script.Parent.Modifs)
local Turbo = require(script.Parent.Turbo)

-- `Bon` : sa dernière place sûre sur la carte, au niveau des pieds, hors de tout mur. `Court` : il est en train de courir.
export type Conduite = { Vitesse: Vector3, Lacet: number, Rotation: number, Turbo: Turbo.Etat, Bon: Vector3?, Court: boolean }
-- Où il roule : les murs de la carte (calculés) et de quoi trouver le sol (rayon qui ne voit que les blocs).
export type Lieu = { Murs: Murs.Murs, Rayon: RaycastParams }

local Conduite = {}

local PRISE = 0.45 -- allure pendant qu'une pince tient une patte
local TOMBE = 0.2 -- allure maximum pendant une chute : il rampe
local ESPACE = 9.5 -- distance gardée entre deux robots : leurs pattes ne se mélangent pas
local ESPACE_ELAN = 7.5 -- pendant un élan : il vient percuter
local DOS = { Haut = 3, Large = 4.8 } -- place où l'on se pose sur le dos d'un autre robot
local ECARTE = 5 -- studs par seconde, au plus, pour s'écarter
local VITE = 24 -- plus vite, il freine fort : fin d'élan, ou coup reçu
local PLACE_ELAN = 2 -- studs libres qu'il faut pour s'élancer
local BAISSE = 1.7 -- à terre, la racine descend d'autant
local COINS =
	{ Vector3.zero, Vector3.new(2.4, 0, 2.4), Vector3.new(-2.4, 0, 2.4), Vector3.new(2.4, 0, -2.4), Vector3.new(-2.4, 0, -2.4) }
local PLAT = Vector3.new(1, 0, 1)
local ENFONCE = Reglages.Racine.Hauteur - BAISSE - 0.4 -- son centre n'est jamais plus près du sol

function Conduite.nouvelle(racine: BasePart): Conduite
	local _, y = racine.CFrame:ToOrientation()
	local equipement = Modifs.lire(if racine.Parent then racine.Parent:GetAttribute("Equipement") else nil)
	return { Vitesse = Vector3.zero, Lacet = y, Rotation = 0, Turbo = Turbo.nouveau(Modifs.turbos(equipement)), Bon = nil, Court = false }
end

-- Hauteur moyenne du sol sous le robot, et la plus haute ; nil s'il n'y a rien dessous. Au bord d'un toit, seul le toit compte.
local function hauteurSol(cf: CFrame, rayon: RaycastParams): (number?, number?)
	local hauteurs: { number } = {}
	local haute = -math.huge
	for _, d in COINS do
		local touche = workspace:Raycast(cf * d, Vector3.new(0, -30, 0), rayon)
		if touche then
			table.insert(hauteurs, touche.Position.Y)
			haute = math.max(haute, touche.Position.Y)
		end
	end
	local somme, n = 0, 0
	for _, y in hauteurs do
		if y >= haute - Murs.Robot.Bas then
			somme += y
			n += 1
		end
	end
	if n == 0 then
		return nil, nil
	end
	return somme / n, haute
end

-- Ses pieds, vus du centre de la carte.
local function pieds(c: Conduite, r: BasePart, lieu: Lieu): Vector3
	return r.Position - lieu.Murs.Carte.Centre - Vector3.new(0, Reglages.Racine.Hauteur, 0)
end

-- Coup reçu : le robot est repoussé, puis freine tout seul.
function Conduite.pousser(c: Conduite, poussee: Vector3)
	c.Vitesse += poussee
end

-- Peut-il sauter ou s'élancer ? Pas en tombant, tenu, sonné, en garde ou sans aucune patte.
-- Celui qui tient une patte peut s'élancer (`elan`) : c'est ainsi qu'il l'arrache d'un coup.
local function libre(modele: Instance, elan: boolean?): boolean
	return not (
		modele:GetAttribute("Detruit")
		or modele:GetAttribute("Chute")
		or (modele:GetAttribute("Prise") and not (elan and modele:GetAttribute("Tient")))
		or modele:GetAttribute("Bloque")
		or modele:GetAttribute("Etourdi")
		or modele:GetAttribute("Gele")
	) and Equilibre.etat(modele:GetAttribute("Pattes") :: string?).Restantes > 0
end

-- Trop près d'un autre robot : la vitesse vers lui s'annule et il s'écarte en douceur, sans rester bloqué.
-- Tous les corps des robots se traversent (aucun choc de Roblox) : c'est ici, et seulement ici, qu'ils gardent leurs distances.
local function ecarter(modele: Instance, r: BasePart, vitesse: Vector3, espace: number): Vector3
	for _, autre in (modele.Parent :: Instance):GetChildren() do
		local racine = if autre:IsA("Model") then autre.PrimaryPart else nil
		if autre ~= modele and racine and not autre:GetAttribute("Detruit") then
			local vers = racine.Position - r.Position
			local plat = Vector3.new(vers.X, 0, vers.Z)
			local distance = plat.Magnitude
			if math.abs(vers.Y) < 2.5 and distance < espace then
				local n = if distance > 0.1 then plat / distance else r.CFrame.LookVector * PLAT
				local eloigne = -vitesse:Dot(n)
				local voulu = math.min(ECARTE, (espace - distance) * 2.5)
				if eloigne < voulu then
					vitesse -= n * (voulu - eloigne)
				end
			end
		end
	end
	return vitesse
end

-- Hauteur au-dessus du dos du robot sur lequel il retombe ; nil : personne dessous.
local function dos(modele: Instance, r: BasePart): number?
	local record: number? = nil
	for _, autre in (modele.Parent :: Instance):GetChildren() do
		local racine = if autre:IsA("Model") then autre.PrimaryPart else nil
		if autre ~= modele and racine and not autre:GetAttribute("Detruit") then
			local vers = r.Position - racine.Position
			if vers.Y > 1 and (vers * PLAT).Magnitude < DOS.Large then
				record = math.min(record or math.huge, vers.Y - DOS.Haut)
			end
		end
	end
	return record
end

function Conduite.sauter(c: Conduite, r: BasePart): boolean
	return r.Parent ~= nil and libre(r.Parent) and Turbo.sauter(c.Turbo)
end

-- Élan : tout droit, à vitesse constante, et il s'arrête net contre un mur. Collé à un mur, il ne part pas.
function Conduite.dash(c: Conduite, r: BasePart, vers: Vector3, lieu: Lieu): boolean
	if r.Parent == nil or vers.Magnitude < 0.1 or not libre(r.Parent, true) then
		return false
	end
	local depuis = c.Bon or pieds(c, r, lieu)
	local arrive = lieu.Murs:aller(depuis, depuis + vers.Unit * PLACE_ELAN, Murs.Robot)
	return (arrive - depuis):Dot(vers.Unit) >= PLACE_ELAN * 0.6 and Turbo.dash(c.Turbo, vers.Unit)
end

-- `voulu` : direction dans le monde, longueur 0 à 1. `turbo` : saut maintenu, pour voler. `courir` : il voudrait courir ; en garde, une
-- patte dans une pince ou à terre, il marche. Ses chocs avec la carte sont calculés ici (Murs) : sa boîte, plus petite, ne touche
-- jamais un mur.
function Conduite.avancer(c: Conduite, r: BasePart, voulu: Vector3, dt: number, lieu: Lieu, turbo: boolean?, courir: boolean?)
	local modele = r.Parent
	local moteur = r:FindFirstChild("Moteur") :: LinearVelocity?
	local cap = r:FindFirstChild("Cap") :: AlignOrientation?
	if not (modele and moteur and cap) or modele:GetAttribute("Detruit") then
		return
	end
	local etat = Equilibre.etat(modele:GetAttribute("Pattes") :: string?)
	local chute = modele:GetAttribute("Chute") == true

	local allure = etat.Allure * (if modele:GetAttribute("Prise") then PRISE else 1) * Modifs.blindage(Modifs.lire(modele:GetAttribute("Equipement"))).Allure
	if modele:GetAttribute("Ralenti") then
		allure *= Modifs.Gel.Allure -- touché par un canon cryo
	end
	if modele:GetAttribute("Bloque") then
		allure *= Combat.AllureGarde
	end
	if chute then
		allure = math.min(allure, TOMBE)
	end
	if modele:GetAttribute("Etourdi") or modele:GetAttribute("Gele") then
		allure, voulu = 0, Vector3.zero -- bouclier brisé, ou partie pas encore commencée : il ne peut rien faire
	end
	c.Court = courir == true and voulu.Magnitude > 0.5 and etat.Debout and not (chute or modele:GetAttribute("Prise") or modele:GetAttribute("Bloque"))
	local vitesse = Reglages.Vitesse * (if c.Court then Reglages.Course else 1)

	-- Où l'a mis la dernière image ? S'il est entré dans un mur, il en ressort avant qu'on le voie.
	c.Turbo.Eau = lieu.Murs.Carte.Eau
	local ici = pieds(c, r, lieu)
	-- Une image figée pendant une chute l'a fait passer sous le sol : on cherche depuis sa dernière hauteur.
	local bon = c.Bon
	local manque = if bon then lieu.Murs.Carte.Centre.Y + bon.Y + Reglages.Racine.Hauteur - r.Position.Y else 0
	local sol, haute = hauteurSol(r.CFrame + Vector3.new(0, math.max(manque, 0), 0), lieu.Rayon)
	local enfonce = if sol then sol + ENFONCE - r.Position.Y else 0
	if enfonce > 0 then
		r.CFrame += Vector3.new(0, enfonce, 0)
		r.AssemblyLinearVelocity *= PLAT
		ici += Vector3.new(0, enfonce, 0)
	end
	if sol and haute and not c.Turbo.Air then
		-- À terre, son corps est plus bas que ses pieds. La patte la plus haute décide de ce qu'il peut enjamber : dans un angle entre
		-- trois niveaux, la moyenne prendrait une marche pour un mur, et il resterait coincé.
		ici = Vector3.new(ici.X, haute - lieu.Murs.Carte.Centre.Y, ici.Z)
	end
	local place = lieu.Murs:conduire(bon, ici, Vector3.zero, dt, Murs.Robot)
	if bon and place.Y < bon.Y - 1e-3 then
		local _, passe = lieu.Murs:degager(place, Murs.Robot)
		local _, passait = lieu.Murs:degager(bon, Murs.Robot)
		if passait and not passe then
			-- Il retombe entre deux murs trop proches pour son corps : il reste posé dessus, et peut en repartir.
			ici = Vector3.new(ici.X, bon.Y, ici.Z)
			place = lieu.Murs:conduire(bon, ici, Vector3.zero, dt, Murs.Robot)
			r.CFrame += Vector3.new(0, lieu.Murs.Carte.Centre.Y + bon.Y + Reglages.Racine.Hauteur - r.Position.Y, 0)
			r.AssemblyLinearVelocity *= PLAT
		end
	end
	c.Bon = place
	if ((place - ici) * PLAT).Magnitude > 0.02 then
		r.CFrame += (place - ici) * PLAT
	end
	local haut = if sol then r.Position.Y - sol - Reglages.Racine.Hauteur else 30
	local plafond = lieu.Murs:dessus(Vector3.new(place.X, ici.Y, place.Z), Murs.Robot) - ici.Y - Murs.Robot.Haut
	local montee, coince = Turbo.avancer(c.Turbo, dt, turbo == true and libre(modele), haut, plafond, if c.Turbo.Air then dos(modele, r) else nil)
	if montee and not modele:GetAttribute("Prise") then
		allure = math.max(allure, 0.7) * 1.15 -- en l'air, les pattes ne comptent plus
	end

	-- Un robot bancal est tiré du côté où il lui manque des pattes : il faut corriger sa route.
	local tire = CFrame.Angles(0, c.Lacet, 0):VectorToWorldSpace(etat.Penche) * 1.6 * voulu.Magnitude
	local but3 = (voulu + tire) * vitesse * allure
	if but3.Magnitude > vitesse * allure then
		but3 = but3.Unit * vitesse * allure
	end
	local ecart = but3 - c.Vitesse
	local pas = Reglages.Acceleration * (if c.Court then Reglages.Course else 1) * dt
	c.Vitesse = if ecart.Magnitude > pas then c.Vitesse + ecart.Unit * pas else but3
	local elan = c.Turbo.Dash > 0
	if elan then
		c.Vitesse = c.Turbo.Vers * Turbo.VitesseDash
	elseif c.Vitesse.Magnitude > VITE then
		c.Vitesse *= math.exp(-9 * dt)
	end
	if coince then
		c.Vitesse += CFrame.Angles(0, c.Lacet, 0).LookVector * 16 -- posé sur un robot : il glisse à côté
	end
	if (elan or not montee) and not modele:GetAttribute("Prise") then
		c.Vitesse = ecarter(modele, r, c.Vitesse, if elan then ESPACE_ELAN else ESPACE)
	end

	-- Jamais dans un mur, quelle que soit la vitesse ; son corps s'arrête tout de suite, sans attendre que le moteur freine.
	local _, permise, gene = lieu.Murs:conduire(place, place, c.Vitesse, dt, Murs.Robot)
	if gene then
		c.Vitesse = permise
		if elan then
			c.Turbo.Dash = 0
			if c.Vitesse.Magnitude > Reglages.Vitesse then
				c.Vitesse = c.Vitesse.Unit * Reglages.Vitesse
			end
		end
		r.AssemblyLinearVelocity = c.Vitesse + Vector3.new(0, r.AssemblyLinearVelocity.Y, 0)
	end

	-- Le robot marche tout de suite dans la bonne direction et se tourne en chemin.
	local but = 0
	if voulu.Magnitude > 0.05 then
		local reste = (math.atan2(-voulu.X, -voulu.Z) - c.Lacet + math.pi) % (2 * math.pi) - math.pi
		local maximum = Reglages.Rotation * etat.Tourne
		but = math.clamp(reste * 5, -maximum, maximum)
	end
	c.Rotation += (but - c.Rotation) * (1 - math.exp(-10 * dt))
	c.Lacet += c.Rotation * dt
	cap.CFrame = CFrame.Angles(0, c.Lacet, 0)

	local force = r:GetMass() * 700
	moteur.MaxAxesForce = Vector3.new(force, force, force)
	if montee then
		moteur.VectorVelocity = c.Vitesse + Vector3.new(0, montee, 0)
	elseif sol then
		local hauteur = Reglages.Racine.Hauteur - (if chute or not etat.Debout then BAISSE else 0)
		local suivre = math.clamp((sol + hauteur - r.Position.Y) * 10, -30, 14)
		moteur.VectorVelocity = c.Vitesse + Vector3.new(0, suivre, 0)
	end
end

return Conduite

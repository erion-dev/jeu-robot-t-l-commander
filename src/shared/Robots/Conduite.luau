--!strict
--!native
-- Fait avancer la racine d'un robot : même code pour un joueur (sur son écran) et pour l'IA (serveur).

local Murs = require(script.Parent.Parent.Cartes.Murs)
local Pieges = require(script.Parent.Parent.Cartes.Pieges)
local Reglages = require(script.Parent.Arachnide)
local Combat = require(script.Parent.Combat)
local Equilibre = require(script.Parent.Equilibre)
local Modifs = require(script.Parent.Modifs)
local Taille = require(script.Parent.Taille)
local Turbo = require(script.Parent.Turbo)

-- `Passe` : il vient de ressortir d'un passage ; à celui qui le lit de l'effacer.
-- `Bon` : sa dernière place sûre sur la carte, au niveau des pieds, hors de tout mur. `Court` : il est en train de courir.
-- `Traine` : la chaîne d'un harpon le tire.
export type Conduite = { Vitesse: Vector3, Lacet: number, Rotation: number, Turbo: Turbo.Etat, Bon: Vector3?, Court: boolean, Passe: boolean?, Traine: Traine? }
-- Vers un robot (`Vers`) ou un point du décor, jusqu'à `Arret` studs de lui, pendant `Reste` secondes au plus.
export type Traine = { Vers: BasePart?, Point: Vector3?, Vitesse: number, Arret: number, Reste: number }
-- Où il roule : les murs de la carte (calculés) et de quoi trouver le sol (rayon qui ne voit que les blocs). Un géant a les siens
-- (Conduite.corps, et sans ce qu'il casse) : pour lui, seul le sol qui tient toujours est du sol.
export type Lieu = { Murs: Murs.Murs, Rayon: RaycastParams }

local Conduite = {}

local PRISE = 0.45 -- allure pendant qu'une pince tient une patte
local TOMBE = 0.2 -- allure maximum pendant une chute : il rampe
local ESPACE = 9.5 -- distance gardée entre deux robots : leurs pattes ne se mélangent pas
local ESPACE_ELAN = 7.5 -- pendant un élan : il vient percuter
local DOS = { Haut = 3, Large = 4.8 } -- place où l'on se pose sur le dos d'un autre robot
local ECARTE = 5 -- studs par seconde, au plus, pour s'écarter
local VITE = 24 -- plus vite, il freine fort : fin d'élan, ou coup reçu
local FREIN, FREIN_LUNE = 9, 4 -- à quel point : sur la Lune, un coup l'envoie deux fois plus loin
local PLACE_ELAN = 2 -- studs libres qu'il faut pour s'élancer
local BAISSE = 1.7 -- à terre, la racine descend d'autant
local COINS =
	{ Vector3.zero, Vector3.new(2.4, 0, 2.4), Vector3.new(-2.4, 0, 2.4), Vector3.new(2.4, 0, -2.4), Vector3.new(-2.4, 0, -2.4) }
local PLAT = Vector3.new(1, 0, 1)
local CORPS_BAS = Murs.Robot.Bas

local corps: { [number]: Murs.Corps } = { [1] = Murs.Robot }

-- Le corps que les murs arrêtent, à cette taille.
function Conduite.corps(taille: number): Murs.Corps
	local x = corps[taille]
	if not x then
		local r = Murs.Robot
		x = { Rayon = r.Rayon * taille, Bas = r.Bas * taille, Haut = r.Haut * taille, Bord = r.Bord * taille }
		corps[taille] = x
	end
	return x
end

function Conduite.nouvelle(racine: BasePart): Conduite
	local _, y = racine.CFrame:ToOrientation()
	local equipement = Modifs.lire(if racine.Parent then racine.Parent:GetAttribute("Equipement") else nil)
	local turbos = if Taille.de(racine.Parent) > 1 then Taille.Geant.Turbos else Modifs.turbos(equipement)
	return { Vitesse = Vector3.zero, Lacet = y, Rotation = 0, Turbo = Turbo.nouveau(turbos), Bon = nil, Court = false }
end

-- Hauteur moyenne du sol sous le robot, et la plus haute ; nil s'il n'y a rien dessous. Au bord d'un toit, seul le toit compte.
local function hauteurSol(cf: CFrame, lieu: Lieu, taille: number): (number?, number?)
	local hauteurs: { number } = {}
	local haute = -math.huge
	local centre = lieu.Murs.Carte.Centre
	for _, d in COINS do
		local y: number? = nil
		if taille > 1 then
			local p = cf * (d * taille) - centre
			y = lieu.Murs:sol(p.X, p.Z, p.Y - (Reglages.Racine.Hauteur - CORPS_BAS) * taille)
			y = if y then y + centre.Y else nil
		else
			local touche = workspace:Raycast(cf * d, Vector3.new(0, -30, 0), lieu.Rayon)
			y = if touche then touche.Position.Y else nil
		end
		if y then
			table.insert(hauteurs, y)
			haute = math.max(haute, y)
		end
	end
	local somme, n = 0, 0
	for _, y in hauteurs do
		if y >= haute - CORPS_BAS * taille then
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
	return r.Position - lieu.Murs.Carte.Centre - Vector3.new(0, Reglages.Racine.Hauteur * Taille.de(r.Parent), 0)
end

-- Coup reçu : le robot est repoussé, puis freine tout seul.
function Conduite.pousser(c: Conduite, poussee: Vector3)
	c.Vitesse += poussee
end

-- La chaîne d'un harpon le tire. `haut` : vitesse vers le haut, pour atteindre un point plus haut que lui.
function Conduite.trainer(c: Conduite, traine: Traine, haut: number?)
	c.Traine = table.clone(traine) -- chacun compte son propre temps
	c.Turbo.Dash = 0
	if haut and haut > 0 then
		Turbo.lancer(c.Turbo, haut)
	end
end

-- Vitesse que la chaîne lui donne ; nil : elle vient de lâcher.
local function tirer(c: Conduite, r: BasePart, dt: number): Vector3?
	local t = c.Traine :: Traine
	t.Reste -= dt
	local but = if t.Vers then t.Vers.Position else t.Point
	local ecart = if but then (but - r.Position) * PLAT else Vector3.zero
	local modele = r.Parent :: Instance
	if t.Reste <= 0 or not but or (t.Vers and not t.Vers.Parent) or ecart.Magnitude <= t.Arret or modele:GetAttribute("Prise") or modele:GetAttribute("Carapace") then
		return nil
	end
	return ecart.Unit * math.min(t.Vitesse, (ecart.Magnitude - t.Arret) / math.max(dt, 1e-3) + 4)
end

-- Peut-il sauter ou s'élancer ? Pas en tombant, tenu, sonné, en garde, dans un filet ou sans aucune patte.
-- Celui qui tient une patte peut s'élancer (`elan`) : c'est ainsi qu'il l'arrache d'un coup.
local function libre(modele: Instance, elan: boolean?): boolean
	return not (
		modele:GetAttribute("Detruit")
		or modele:GetAttribute("Chute")
		or (modele:GetAttribute("Prise") and not (elan and modele:GetAttribute("Tient")))
		or modele:GetAttribute("Bloque")
		or modele:GetAttribute("Etourdi")
		or modele:GetAttribute("Gele")
		or modele:GetAttribute("Carapace")
		or modele:GetAttribute("Entrave")
	) and Equilibre.etat(modele:GetAttribute("Pattes") :: string?).Restantes > 0
end

-- Trop près d'un autre robot : la vitesse vers lui s'annule et il s'écarte en douceur, sans rester bloqué.
-- Tous les corps des robots se traversent (aucun choc de Roblox) : c'est ici, et seulement ici, qu'ils gardent leurs distances. Un géant
-- passe au-dessus des autres.
local function ecarter(modele: Instance, r: BasePart, vitesse: Vector3, espace: number): Vector3
	for _, autre in (modele.Parent :: Instance):GetChildren() do
		local racine = if autre:IsA("Model") then autre.PrimaryPart else nil
		if autre ~= modele and racine and not autre:GetAttribute("Detruit") and Taille.de(autre) == Taille.de(modele) then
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
		if autre ~= modele and racine and not autre:GetAttribute("Detruit") and Taille.de(autre) == Taille.de(modele) then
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
	local arrive = lieu.Murs:aller(depuis, depuis + vers.Unit * PLACE_ELAN, Conduite.corps(Taille.de(r.Parent)))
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
	local k = Taille.de(modele)
	local geant = if k > 1 then Taille.Geant else nil
	local corpsRobot = Conduite.corps(k)
	local debout = Reglages.Racine.Hauteur * k -- hauteur de son centre

	local allure = etat.Allure * (if modele:GetAttribute("Prise") then PRISE else 1) * Modifs.allure(Modifs.lire(modele:GetAttribute("Equipement")))
	if modele:GetAttribute("Ralenti") then
		allure *= Modifs.Gel.Allure -- touché par un canon cryo
	end
	if geant and modele:GetAttribute("Rage") then
		allure *= geant.Rage.Vitesse
	end
	allure *= (modele:GetAttribute("Entrave") or 1) :: number -- dans un filet
	if modele:GetAttribute("Bloque") then
		allure *= Combat.AllureGarde
	end
	if chute then
		allure = math.min(allure, TOMBE)
	end
	if modele:GetAttribute("Etourdi") or modele:GetAttribute("Gele") or modele:GetAttribute("Carapace") then
		allure, voulu = 0, Vector3.zero -- bouclier brisé, carapace fermée, ou partie pas encore commencée : il ne peut rien faire
	end
	c.Court = courir == true and voulu.Magnitude > 0.5 and etat.Debout and not (chute or modele:GetAttribute("Prise") or modele:GetAttribute("Bloque"))
	local vitesse = Reglages.Vitesse * (if c.Court then (if geant then geant.Course else Reglages.Course) elseif geant then geant.Vitesse else 1)

	-- Où l'a mis la dernière image ? S'il est entré dans un mur, il en ressort avant qu'on le voie.
	c.Turbo.Eau, c.Turbo.Lune = lieu.Murs.Carte.Eau, lieu.Murs.Carte.Lune
	local ici = pieds(c, r, lieu)
	-- Une image figée pendant une chute l'a fait passer sous le sol : on cherche depuis sa dernière hauteur.
	local bon = c.Bon
	local manque = if bon then lieu.Murs.Carte.Centre.Y + bon.Y + debout - r.Position.Y else 0
	local sol, haute = hauteurSol(r.CFrame + Vector3.new(0, math.max(manque, 0), 0), lieu, k)
	-- Son centre n'est jamais plus près du sol que quand il est à terre.
	local enfonce = if sol then sol + debout - (BAISSE + 0.4) * k - r.Position.Y else 0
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
	local place = lieu.Murs:conduire(bon, ici, Vector3.zero, dt, corpsRobot)
	if bon and place.Y < bon.Y - 1e-3 then
		local _, passe = lieu.Murs:degager(place, corpsRobot)
		local _, passait = lieu.Murs:degager(bon, corpsRobot)
		if passait and not passe then
			-- Il retombe entre deux murs trop proches pour son corps : il reste posé dessus, et peut en repartir.
			ici = Vector3.new(ici.X, bon.Y, ici.Z)
			place = lieu.Murs:conduire(bon, ici, Vector3.zero, dt, corpsRobot)
			r.CFrame += Vector3.new(0, lieu.Murs.Carte.Centre.Y + bon.Y + debout - r.Position.Y, 0)
			r.AssemblyLinearVelocity *= PLAT
		end
	end
	c.Bon = place
	local sortie = if geant or modele:GetAttribute("Prise") then nil else Pieges.passage(lieu.Murs.Carte, place, voulu)
	if sortie then
		-- Il entre dans un mur et ressort d'un autre, à la même allure et dans le même sens.
		c.Bon, c.Passe = sortie, true
		r.CFrame += lieu.Murs.Carte.Centre + sortie + Vector3.new(0, r.Position.Y - lieu.Murs.Carte.Centre.Y - place.Y, 0) - r.Position
		return
	end
	if ((place - ici) * PLAT).Magnitude > 0.02 then
		r.CFrame += (place - ici) * PLAT
	end
	local haut = if sol then r.Position.Y - sol - debout else 30
	local plafond = lieu.Murs:dessus(Vector3.new(place.X, ici.Y, place.Z), corpsRobot) - ici.Y - (if geant then 9.4 * k else corpsRobot.Haut)
	if not (c.Turbo.Air or geant or chute or modele:GetAttribute("Prise") or modele:GetAttribute("Gele")) and Pieges.tremplin(lieu.Murs.Carte, place) then
		Turbo.lancer(c.Turbo, Pieges.Tremplin.Vitesse)
	end
	local montee, coince = Turbo.avancer(c.Turbo, dt, turbo == true and libre(modele), haut, plafond, if c.Turbo.Air then dos(modele, r) else nil)
	if montee and not modele:GetAttribute("Prise") and not modele:GetAttribute("Entrave") then
		allure = math.max(allure, 0.7) * 1.15 -- en l'air, les pattes ne comptent plus
	end

	-- Un robot bancal est tiré du côté où il lui manque des pattes : il faut corriger sa route.
	local tire = CFrame.Angles(0, c.Lacet, 0):VectorToWorldSpace(etat.Penche) * 1.6 * voulu.Magnitude
	local but3 = (voulu + tire) * vitesse * allure
	if but3.Magnitude > vitesse * allure then
		but3 = but3.Unit * vitesse * allure
	end
	local ecart = but3 - c.Vitesse
	local pas = Reglages.Acceleration * (if geant then geant.Acceleration elseif c.Court then Reglages.Course else 1) * (if montee then 1 else lieu.Murs.Carte.Glisse or 1) * dt
	c.Vitesse = if ecart.Magnitude > pas then c.Vitesse + ecart.Unit * pas else but3
	local elan = c.Turbo.Dash > 0
	if elan then
		c.Vitesse = c.Turbo.Vers * Turbo.VitesseDash * (if geant then geant.Elan else 1)
	elseif c.Vitesse.Magnitude > VITE then
		c.Vitesse *= math.exp(-(if lieu.Murs.Carte.Lune then FREIN_LUNE else FREIN) * dt)
	end
	local traine = if c.Traine then tirer(c, r, dt) else nil
	if traine then
		c.Vitesse = traine
	elseif c.Traine then
		c.Traine = nil
		if c.Vitesse.Magnitude > Reglages.Vitesse then
			c.Vitesse = c.Vitesse.Unit * Reglages.Vitesse -- au bout de la chaîne, il s'arrête presque net
		end
	end
	if coince then
		c.Vitesse += CFrame.Angles(0, c.Lacet, 0).LookVector * 16 -- posé sur un robot : il glisse à côté
	end
	if (elan or traine or not montee) and not modele:GetAttribute("Prise") then
		c.Vitesse = ecarter(modele, r, c.Vitesse, if elan or traine then ESPACE_ELAN else ESPACE)
	end

	-- Jamais dans un mur, quelle que soit la vitesse ; son corps s'arrête tout de suite, sans attendre que le moteur freine.
	-- Un tapis roulant l'emporte en plus, sans rien changer à sa marche. Un géant est trop lourd.
	local porte = if montee or geant or modele:GetAttribute("Prise") then Vector3.zero else Pieges.tapis(lieu.Murs.Carte, place)
	local _, permise, gene = lieu.Murs:conduire(place, place, c.Vitesse + porte, dt, corpsRobot)
	if gene then
		-- Un mur arrête aussi ce que le tapis pousse contre lui.
		c.Vitesse = if porte ~= Vector3.zero then permise - porte else permise
		if traine and permise.Magnitude < 12 then
			c.Traine = nil -- un mur l'arrête
		end
		if elan or traine then
			c.Turbo.Dash = 0
			if c.Vitesse.Magnitude > Reglages.Vitesse then
				c.Vitesse = c.Vitesse.Unit * Reglages.Vitesse
			end
		end
		r.AssemblyLinearVelocity = c.Vitesse + porte + Vector3.new(0, r.AssemblyLinearVelocity.Y, 0)
	end

	-- Le robot marche tout de suite dans la bonne direction et se tourne en chemin.
	local but = 0
	if voulu.Magnitude > 0.05 then
		local reste = (math.atan2(-voulu.X, -voulu.Z) - c.Lacet + math.pi) % (2 * math.pi) - math.pi
		local maximum = Reglages.Rotation * etat.Tourne * (if geant then geant.Rotation else 1)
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
		local hauteur = debout - (if chute or not etat.Debout then BAISSE * k else 0)
		local suivre = math.clamp((sol + hauteur - r.Position.Y) * 10, -30, 14)
		moteur.VectorVelocity = c.Vitesse + porte + Vector3.new(0, suivre, 0)
	end
end

return Conduite

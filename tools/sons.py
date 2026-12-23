"""Fabrique les sons du combat par calcul (aucun son emprunté) : assets/sons/<Nom>.ogg.
  python3 tools/sons.py, puis python3 tools/envoyer_modele.py --sons"""
import os, subprocess
import numpy as np

F = 44100
DOSSIER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sons")
rng = np.random.default_rng(7)


def temps(d):
    return np.arange(int(F * d)) / F


def filtre(x, bas, haut):
    s = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / F)
    s *= 1 / (1 + (bas / np.maximum(f, 1)) ** 4) / (1 + (f / haut) ** 4)
    return np.fft.irfft(s, len(x))


def souffle(t, bas, haut, chute, attaque=0.002):
    x = filtre(rng.normal(size=len(t)), bas, haut)
    return x / np.abs(x).max() * np.exp(-t / chute) * np.minimum(t / attaque, 1)


def glisse(t, f0, f1, vitesse, chute):
    f = f1 + (f0 - f1) * np.exp(-t / vitesse)
    return np.sin(2 * np.pi * np.cumsum(f) / F) * np.exp(-t / chute)


def metal(t, base, chute):
    return sum(np.sin(2 * np.pi * base * r * t + i) * np.exp(-t / (chute / (1 + i * 0.5))) / (1 + i * 0.6)
               for i, r in enumerate((1, 1.48, 2.09, 2.76, 3.91, 5.43)))


def enregistrer(nom, x, boucle=False):
    x = np.tanh(x * 1.6)
    x = x / np.abs(x).max() * 0.85
    n = int(F * 0.02)
    if not boucle:
        x[-n:] *= np.linspace(1, 0, n)
    os.makedirs(DOSSIER, exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(F), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", os.path.join(DOSSIER, nom + ".ogg")],
                   input=x.astype(np.float32).tobytes(), check=True)


t = temps(0.9)
enregistrer("Tir", glisse(t, 190, 42, 0.05, 0.22) + 0.7 * souffle(t, 200, 5000, 0.07) + 0.25 * glisse(t, 1500, 200, 0.05, 0.09))
t = temps(0.6)
enregistrer("Impact", 0.6 * metal(t, 310, 0.16) + 0.8 * souffle(t, 300, 7000, 0.04) + 0.6 * glisse(t, 160, 60, 0.03, 0.08))
t = temps(1.3)  # tôle déchirée : rafale de petits craquements, puis chute métallique
craque = souffle(t, 700, 9000, 0.3) * (rng.random(len(t) // 400 + 1).repeat(400)[: len(t)] ** 2)
enregistrer("Arrache", 1.3 * craque + 0.5 * metal(t, 170, 0.4) + 0.6 * glisse(t, 120, 45, 0.08, 0.2))
t = temps(2.2)
enregistrer("Explosion", glisse(t, 110, 28, 0.15, 0.55) + 0.9 * souffle(t, 30, 900, 0.5) + 0.5 * souffle(t, 400, 6000, 0.12) + 0.12 * metal(t, 130, 0.7))
t = temps(0.32)  # un coup de rafale
enregistrer("Rafale", glisse(t, 1700, 260, 0.05, 0.07) + 0.5 * glisse(t, 260, 70, 0.04, 0.09) + 0.35 * souffle(t, 900, 7000, 0.03))
t = temps(0.5)  # le canon chauffe : monte
monte = np.sin(2 * np.pi * np.cumsum(180 + 1100 * (t / 0.5) ** 2) / F)
enregistrer("Charge", (monte + 0.4 * np.sin(2 * np.pi * np.cumsum(361 + 2210 * (t / 0.5) ** 2) / F)) * (t / 0.5) ** 1.3)
t = temps(1.9)  # rayon continu : bourdonnement qui vibre
bourdon = sum(np.sin(2 * np.pi * f * t + 1.5 * np.sin(2 * np.pi * 23 * t)) / (i + 1) for i, f in enumerate((110, 221, 442, 1320)))
enregistrer("Rayon", (bourdon + 0.25 * filtre(rng.normal(size=len(t)), 1200, 8000)) * np.minimum(t / 0.05, 1) * np.minimum((1.9 - t) / 0.2, 1))
t = temps(0.55)
enregistrer("Dash", souffle(t, 250, 4500, 0.16, 0.03) + 0.5 * glisse(t, 320, 70, 0.12, 0.16))
t = temps(1.5)  # turbos, en boucle : la fin est fondue dans le début
x = filtre(rng.normal(size=len(t)), 60, 1300); x = x / np.abs(x).max() + 0.25 * np.sin(2 * np.pi * 74 * t)
n = int(F * 0.5); k = np.linspace(0, 1, n); x[:n] = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k)
enregistrer("Turbo", x[:-n], boucle=True)
t = temps(1.1)
enregistrer("Ecrase", 1.2 * glisse(t, 95, 26, 0.09, 0.3) + 0.7 * souffle(t, 60, 2200, 0.16) + 0.3 * metal(t, 150, 0.35))
t = temps(1.0)  # série de destructions : trois notes qui montent
enregistrer("Serie", sum((np.sin(2 * np.pi * f * (t - d)) + 0.35 * np.sin(4 * np.pi * f * (t - d))) * np.exp(-(t - d) / 0.25) * (t >= d)
                         for f, d in ((523, 0), (659, 0.09), (1046, 0.18))) * 0.6)
t = temps(3.4)  # grenade : claquement, très grave, long roulement
enregistrer("Grenade", 1.4 * glisse(t, 95, 21, 0.22, 1.0) + 0.9 * souffle(t, 700, 9000, 0.06) + 1.1 * souffle(t, 25, 600, 1.0) + 0.35 * souffle(t, 200, 3000, 0.45))
t = temps(0.6)  # laser sur du métal : claquement sec, tôle qui sonne, grésillement qui retombe
gresille = souffle(t, 2500, 11000, 0.16) * (rng.random(len(t) // 180 + 1).repeat(180)[: len(t)] ** 1.5)
enregistrer("LaserTouche", 1.1 * glisse(t, 900, 70, 0.025, 0.1) + 0.55 * metal(t, 540, 0.12) + 0.8 * souffle(t, 600, 9000, 0.03) + 0.8 * gresille)
t = temps(0.12)  # notre coup porte : petit clic
enregistrer("Marque", glisse(t, 2300, 1500, 0.012, 0.022) + 0.35 * souffle(t, 3000, 12000, 0.008))
t = temps(0.55)  # épée : souffle vibrant
enregistrer("Lame", souffle(t, 700, 5200, 0.12, 0.06) + 0.7 * glisse(t, 620, 210, 0.12, 0.16) * (1 + 0.5 * np.sin(2 * np.pi * 38 * t)) * np.minimum(t / 0.05, 1))
t = temps(0.6)  # masse, hache : grand souffle grave
enregistrer("Fauche", souffle(t, 120, 1700, 0.15, 0.09) + 0.4 * glisse(t, 170, 60, 0.15, 0.18) * np.minimum(t / 0.08, 1))
t = temps(1.0)  # lame de plasma qui part
enregistrer("Plasma", glisse(t, 1500, 130, 0.09, 0.3) + 0.6 * glisse(t, 420, 55, 0.12, 0.35) + 0.6 * souffle(t, 500, 8000, 0.14, 0.01))
t = temps(0.9)  # patte remise : verrou, puis soudure
soude = souffle(t, 1800, 9000, 0.3, 0.05) * (rng.random(len(t) // 260 + 1).repeat(260)[: len(t)] ** 1.2)
enregistrer("Soudure", 0.8 * metal(t, 240, 0.12) + 0.9 * glisse(t, 180, 60, 0.03, 0.09) + 1.0 * soude)
t = temps(1.2)  # bouclier brisé : claquement, verre qui tombe en morceaux, énergie qui s'effondre
verre = sum(np.sin(2 * np.pi * f * (t - d)) * np.exp(-np.maximum(t - d, 0) / 0.07) * (t >= d) * k
            for f, d, k in zip(rng.uniform(1700, 6200, 26), rng.uniform(0, 0.55, 26) ** 1.4, rng.uniform(0.2, 0.7, 26)))
enregistrer("Brise", 1.2 * glisse(t, 1300, 60, 0.06, 0.22) + 0.9 * souffle(t, 1500, 11000, 0.07) + 0.55 * verre + 0.5 * glisse(t, 150, 40, 0.1, 0.25))

# ---- Cinématique d'ouverture.
t = temps(9.5)  # le hangar la nuit : nappe grave qui respire, vent dans la tôle, une goutte au loin
nappe = sum(np.sin(2 * np.pi * f * t + p) * a for f, a, p in ((41.2, 1, 0), (61.9, 0.55, 1), (82.6, 0.35, 2), (123.4, 0.16, 0.5))) * (0.75 + 0.25 * np.sin(2 * np.pi * 0.21 * t))
vent = filtre(rng.normal(size=len(t)), 180, 700); vent = vent / np.abs(vent).max() * (0.5 + 0.5 * np.sin(2 * np.pi * 0.13 * t + 1)) ** 2
goutte = sum(np.sin(2 * np.pi * f * (t - d)) * np.exp(-np.maximum(t - d, 0) / 0.35) * (t >= d) for f, d in ((1240, 1.1), (1180, 3.7), (930, 3.95)))
enregistrer("FilmNuit", (0.42 * nappe + 0.35 * vent + 0.05 * goutte) * np.minimum(t / 1.8, 1) * np.minimum((9.5 - t) / 2.5, 1))
t = temps(3.2)  # le robot s'éveille : verrou, courant qui monte, moteurs qui prennent leur régime
f = 38 + 95 * (1 - np.exp(-t / 1.1)); phase = 2 * np.pi * np.cumsum(f) / F
moteur = (np.sin(phase) + 0.5 * np.sin(2 * phase + 0.4) + 0.3 * np.sin(5 * phase) + 0.18 * np.sin(8 * phase)) * np.minimum(t / 0.5, 1) * np.exp(-np.maximum(t - 1.9, 0) / 0.45)
sifflet = np.sin(2 * np.pi * np.cumsum(300 + 1500 * (1 - np.exp(-t / 0.9))) / F) * np.minimum(t / 1.2, 1) * np.exp(-np.maximum(t - 1.7, 0) / 0.4)
enregistrer("FilmReveil", 0.9 * metal(t, 95, 0.4) + 0.75 * moteur + 0.13 * sifflet + 0.35 * souffle(t, 400, 6000, 0.6, 0.4))
t = temps(1.6)  # rangée de lampes : gros contacteur, écho du hangar, tube qui grésille
coup = 1.1 * glisse(t, 170, 48, 0.03, 0.12) + 0.7 * metal(t, 210, 0.18) + 0.6 * souffle(t, 500, 6000, 0.03)
echo = coup.copy()
for d, k in ((0.11, 0.35), (0.23, 0.24), (0.41, 0.14), (0.66, 0.08)):
    n = int(F * d); echo[n:] += k * filtre(coup, 60, 2200)[:-n]
tube = np.sign(np.sin(2 * np.pi * 100 * t)) * 0.04 * np.exp(-t / 0.35)
enregistrer("FilmLampe", echo + tube)
t = temps(1.25)  # vérins qui lèvent le robot : moteur qui force, puis l'air qui s'échappe
f = 95 + 150 * np.sin(np.pi * np.minimum(t / 0.95, 1)) ** 0.8; phase = 2 * np.pi * np.cumsum(f) / F
verin = (np.sin(phase) + 0.6 * np.sin(3 * phase) + 0.35 * np.sin(7 * phase)) * np.minimum(t / 0.06, 1) * np.minimum(np.maximum(0.98 - t, 0) / 0.1, 1)
air = filtre(rng.normal(size=len(t)), 1800, 9000); air = air / np.abs(air).max() * np.exp(-np.maximum(t - 0.92, 0) / 0.09) * (t >= 0.92)
enregistrer("FilmMoteur", 0.6 * verin + 0.75 * air + 0.4 * glisse(t, 130, 45, 0.05, 0.1))
t = temps(5.2)  # titre : cuivres graves, choc, puis une longue résonance claire
cuivre = 0
for f, a in ((41.2, 1), (61.74, 0.7), (82.41, 0.75), (123.47, 0.4), (164.8, 0.3)):
    for ecart in (-0.35, 0, 0.4):
        for h in range(1, 9):
            cuivre = cuivre + a / h * np.sin(2 * np.pi * (f + ecart) * h * t + h * ecart) * np.exp(-t * (0.35 + 0.16 * h)) / 3
clair = sum(np.sin(2 * np.pi * f * (t - d)) * np.exp(-np.maximum(t - d, 0) / 1.1) * (t >= d) for f, d in ((659.3, 0.12), (987.8, 0.24), (1318.5, 0.4)))
enregistrer("FilmTitre", 0.62 * cuivre * np.minimum(t / 0.03, 1) + 1.0 * glisse(t, 90, 27, 0.12, 0.6) + 0.5 * souffle(t, 60, 3000, 0.25) + 0.07 * clair)
t = temps(4.0)  # tension : tambours et basse, quatre secondes en boucle (120 à la minute) ; les queues reviennent au début
piste = np.zeros(len(t))


def poser(x, d, k):
    i = (np.arange(len(x)) + int(F * d)) % len(piste)
    np.add.at(piste, i, x * k)


u = temps(0.9)
tambour = glisse(u, 120, 38, 0.05, 0.2) + 0.3 * souffle(u, 80, 1200, 0.05)
peau = glisse(u, 190, 95, 0.03, 0.09) + 0.35 * souffle(u, 200, 3500, 0.04)
fer = metal(u, 620, 0.05) * 0.4 + 0.5 * souffle(u, 4000, 12000, 0.02)
for mesure in (0, 2):
    for d, k in ((0, 1), (0.75, 0.75), (1.0, 0.9), (1.5, 0.7)):
        poser(tambour, mesure + d, k)
    for d, k in ((0.5, 0.5), (1.25, 0.4), (1.75, 0.55), (1.875, 0.35)):
        poser(peau, mesure + d, k)
for n in range(16):  # basse en croches, qui monte d'un ton à la fin
    f = 41.2 if n < 12 else 46.25; v = temps(0.32)
    corde = sum(np.sin(2 * np.pi * f * h * v) / h * np.exp(-v * (3 + 1.6 * h)) for h in range(1, 10)) * np.minimum(v / 0.008, 1) * np.minimum((0.32 - v) / 0.03, 1)
    poser(corde, n * 0.25, 0.5 if n % 4 else 0.7)
    poser(fer, n * 0.25, 0.1 if n % 2 else 0.18)
enregistrer("FilmTension", piste * 0.75, boucle=True)
t = temps(6.0)  # néons : bourdonnement du secteur, un tube qui grésille, l'air d'un grand sous-sol ; boucle sans couture
ronfle = sum(np.sin(2 * np.pi * 50 * h * t + h) * k for h, k in ((1, .5), (2, 1), (4, .5), (6, .28), (8, .16), (12, .08), (16, .05)))
ronfle *= 1 + .12 * np.sin(2 * np.pi * t / 6 * 2)
hasard = np.random.default_rng(11)
spectre = np.fft.rfft(hasard.standard_normal(len(t))); f = np.fft.rfftfreq(len(t), 1 / F)  # bruit périodique : la fin rejoint le début
air = np.fft.irfft(spectre * np.exp(-((np.log2(np.maximum(f, 1) / 140)) ** 2) / 2.2), len(t)); air /= np.abs(air).max()
grain = np.fft.irfft(np.fft.rfft(hasard.standard_normal(len(t))) * ((f > 3000) & (f < 9000)), len(t)); grain /= np.abs(grain).max()
porte = np.zeros(len(t))
for d, l in ((1.1, .16), (1.34, .05), (3.7, .22), (4.02, .07), (5.2, .04)):
    porte[int(d * F):int((d + l) * F)] = 1
porte = np.convolve(porte, np.hanning(200) / np.hanning(200).sum(), "same")
enregistrer("Neons", ronfle * .16 + air * .5 + grain * porte * (.5 + .5 * np.sign(np.sin(2 * np.pi * 100 * t))) * .5, boucle=True)

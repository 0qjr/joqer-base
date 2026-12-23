const MUSIQUES = CHARGEMENT.Musiques ?? [
  { fichier: 'black-bleu.ogg', titre: 'BLACK BLEU', artiste: 'LGZ', gain: 0.6 },
  { fichier: 'la-donneuse.ogg', titre: 'La donneuse', artiste: 'Lagui ft. Gazo', gain: 1 },
  { fichier: 'toujours-le-meme.ogg', titre: 'Toujours Le Même', artiste: 'GMT', gain: 0.75 },
];
const VOLUME_DEPART = CHARGEMENT.Volume ?? 0.25;

const lecteur = document.getElementById('lecteur');
const son = new Audio();
let volume = Number(localStorage.getItem('volume') ?? VOLUME_DEPART);
if (!(volume >= 0 && volume <= 1)) volume = VOLUME_DEPART;
let piste = Math.floor(Math.random() * MUSIQUES.length);
let manquantes = 0;
let voulu = true;

function etat() {
  lecteur.classList.toggle('pause', son.paused);
  document.getElementById('lecture').setAttribute('aria-label', son.paused ? 'Lire la musique' : 'Mettre la musique en pause');
}

const niveau = () => volume * (MUSIQUES[piste].gain ?? 1);

let montee = 0;
function monter() {
  clearInterval(montee);
  son.volume = 0;
  let pas = 0;
  montee = setInterval(() => {
    pas += 1;
    son.volume = niveau() * Math.min(1, pas / 20);
    if (pas >= 20) clearInterval(montee);
  }, 60);
}

function lire() {
  voulu = true;
  son.play().catch(() => addEventListener('pointerdown', () => { if (voulu && son.paused) son.play().catch(() => {}); }, { once: true }));
}

function charger(index) {
  piste = (index + MUSIQUES.length) % MUSIQUES.length;
  const musique = MUSIQUES[piste];
  document.getElementById('titre').textContent = musique.titre;
  document.getElementById('artiste').textContent = musique.artiste;
  ouvrir(musique.fichier);
}

let demande = 0;
let enMemoire = '';
async function ouvrir(fichier) {
  demande += 1;
  const numero = demande;
  let source = fichier;
  if (!estLien(fichier)) {
    source = `musiques/${fichier}`;
    try {
      const reponse = await fetch(source);
      if (reponse.ok) source = URL.createObjectURL(await reponse.blob());
    } catch {}
  }
  if (numero !== demande) {
    if (source.startsWith('blob:')) URL.revokeObjectURL(source);
    return;
  }
  if (enMemoire) URL.revokeObjectURL(enMemoire);
  enMemoire = source.startsWith('blob:') ? source : '';
  son.src = source;
  monter();
  lire();
}

son.addEventListener('playing', () => { manquantes = 0; lecteur.hidden = false; etat(); });
son.addEventListener('pause', etat);
son.addEventListener('loadedmetadata', () => { lecteur.hidden = false; });
son.addEventListener('ended', () => charger(piste + 1));
son.addEventListener('error', () => {
  manquantes += 1;
  if (manquantes < MUSIQUES.length) charger(piste + 1); else lecteur.hidden = true;
});

document.getElementById('lecture').addEventListener('click', () => {
  if (son.paused) lire(); else { voulu = false; son.pause(); }
});
document.getElementById('suivante').addEventListener('click', () => charger(piste + 1));
const reglage = document.getElementById('volume');
reglage.value = Math.round(volume * 100);
reglage.addEventListener('input', () => {
  clearInterval(montee);
  volume = reglage.value / 100;
  son.volume = niveau();
  localStorage.setItem('volume', volume);
});

addEventListener('message', ({ data }) => {
  if (data?.eventName !== 'joqerFin') return;
  clearInterval(montee);
  const depart = son.volume;
  let pas = 0;
  montee = setInterval(() => {
    pas += 1;
    son.volume = depart * Math.max(0, 1 - pas / 25);
    if (pas >= 25) clearInterval(montee);
  }, 60);
});

if (MUSIQUES.length) charger(piste);

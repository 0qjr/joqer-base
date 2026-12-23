const REGLAGES = window.nuiHandoverData ?? {};
const IDENTITE = REGLAGES.identite ?? {};
const CHARGEMENT = REGLAGES.chargement ?? {};
const estLien = (texte) => typeof texte === 'string' && /^(https|nui):\/\//.test(texte);

const CONSEILS = CHARGEMENT.Conseils?.length ? CHARGEMENT.Conseils : [
  "Toute interaction hostile doit être précédée d'un jeu de rôle clair.",
  "F1 ouvre le menu principal, F5 ouvre l'inventaire.",
  "Maintenez Alt pour interagir avec ce qui vous entoure.",
  "F3 change la portée de votre voix.",
];
const DUREE_CONSEIL = 7000;

const calme = matchMedia('(prefers-reduced-motion: reduce)').matches;
const el = (id) => document.getElementById(id);

const ROSE = '#ff2e7e';
const principale = /^#[0-9a-f]{6}$/i.test(IDENTITE.Couleur ?? '') ? IDENTITE.Couleur.toLowerCase() : ROSE;
document.documentElement.style.setProperty('--rose', principale);
if (IDENTITE.Nom) document.title = IDENTITE.Nom;
const DUREE_ANIME = 10 - 1 / 30;
const ATTENTE_VIDEO = 12000;
const ETAPES = {
  INIT_CORE: 'Démarrage du jeu',
  INIT_BEFORE_MAP_LOADED: 'Préparation de la carte',
  INIT_AFTER_MAP_LOADED: 'Chargement du monde',
  INIT_SESSION: 'Connexion à la session',
};
const corps = document.body;
const anime = el('anime');
let cible = 0;
let affiche = 0;
let pret = false;
let fin = false;
let finJouee = false;

function dire(texte) {
  if (texte) for (const e of document.querySelectorAll('.etape')) e.textContent = texte;
}

function progresser(fraction) {
  if (!Number.isFinite(fraction)) return;
  cible = Math.max(cible, Math.min(1, fraction));
  if (cible >= 1) dire('Lancement des scripts');
}

function terminer() {
  fin = true;
  if (corps.classList.contains('perso') || !pret) corps.classList.add('sortie');
}

const ACTIONS = {
  loadProgress: (d) => progresser(Number(d.loadFraction)),
  startInitFunction: (d) => dire(ETAPES[d.type]),
  startDataFileEntries: () => dire('Chargement de la carte'),
  joqerFin: terminer,
};
addEventListener('message', ({ data }) => {
  if (data && Object.hasOwn(ACTIONS, data.eventName)) ACTIONS[data.eventName](data);
});
const apercu = parseInt(location.hash.slice(1), 10);
if (apercu >= 0) { progresser(apercu / 100); affiche = cible; }

function ecranJoqer() {
  corps.classList.remove('perso');
  anime.addEventListener('loadeddata', () => { pret = true; }, { once: true });
  anime.addEventListener('error', () => { corps.classList.add('perso'); }, { once: true });
  fetch('joqer.webm').then((r) => r.blob())
    .then((b) => { anime.src = URL.createObjectURL(new Blob([b], { type: 'video/webm' })); })
    .catch(() => { anime.src = 'joqer.webm'; });
}

function ecranPerso(lien) {
  corps.classList.add('perso');
  const video = Object.assign(document.createElement('video'), { id: 'video', muted: true, loop: true, autoplay: true, playsInline: true });
  let abandon = 0;
  const renoncer = () => {
    clearTimeout(abandon);
    if (!video.isConnected) return;
    video.remove();
    ecranJoqer();
  };
  abandon = setTimeout(renoncer, ATTENTE_VIDEO);
  video.addEventListener('loadeddata', () => { if (video.videoWidth) clearTimeout(abandon); else renoncer(); }, { once: true });
  video.addEventListener('error', renoncer, { once: true });
  corps.prepend(video);
  video.src = lien;
  video.play().catch(() => {});
}

if (estLien(CHARGEMENT.Video)) ecranPerso(CHARGEMENT.Video); else ecranJoqer();

const toile = el('losanges');
const ctx = toile.getContext('2d');
const pluie = Array.from({ length: calme ? 0 : 26 }, (_, i) => {
  const x = Math.random() * 0.3;
  return { x: i % 2 ? x : 1 - x, y: Math.random(), h: 4 + Math.random() * 9, vitesse: 0.025 + Math.random() * 0.045, angle: Math.random() * 6.28, rose: i % 3 === 0 };
});

function redimensionner() {
  toile.width = innerWidth;
  toile.height = innerHeight;
}

function pleuvoir(delta) {
  const { width, height } = toile;
  ctx.clearRect(0, 0, width, height);
  for (const p of pluie) {
    p.y += p.vitesse * delta;
    p.angle += delta * 1.3;
    if (p.y > 1.03) p.y = -0.03;
    const h = p.h * height / 1080 * 1.6;
    const l = h / 1.732 * Math.abs(Math.cos(p.angle)) + 0.4;
    const x = p.x * width + Math.sin(p.angle * 0.5) * 14;
    const y = p.y * height;
    ctx.globalAlpha = p.rose ? 0.75 : 0.3;
    ctx.fillStyle = p.rose ? principale : '#fff';
    ctx.beginPath();
    ctx.moveTo(x, y - h);
    ctx.lineTo(x + l, y);
    ctx.lineTo(x, y + h);
    ctx.lineTo(x - l, y);
    ctx.fill();
  }
}

function avancer(delta) {
  const but = fin ? 1 : Math.min(cible, 0.99);
  affiche += (but - affiche) * (1 - Math.exp(-delta * (fin ? 9 : 4)));
  if (Math.abs(but - affiche) < 0.002) affiche = but;
  const p = Math.round(affiche * 100);
  el('pourcentage').textContent = `${p} %`;
  el('remplissage').style.width = `${affiche * 100}%`;
  el('barre').setAttribute('aria-valuenow', p);
  if (!pret || finJouee || corps.classList.contains('perso')) return;
  if (fin && affiche >= 1) {
    finJouee = true;
    corps.classList.add('fin');
    anime.currentTime = DUREE_ANIME;
    anime.play().catch(() => {});
    setTimeout(() => corps.classList.add('sortie'), 1500);
  } else if (!anime.seeking && Math.abs(anime.currentTime - affiche * DUREE_ANIME) > 0.016) {
    anime.currentTime = affiche * DUREE_ANIME;
  }
}

let dernier = performance.now();
function boucle(maintenant) {
  requestAnimationFrame(boucle);
  const delta = Math.min(0.1, (maintenant - dernier) / 1000);
  dernier = maintenant;
  if (!corps.classList.contains('perso')) pleuvoir(delta);
  avancer(delta);
}

let conseil = 0;
el('conseil').textContent = CONSEILS[0];
setInterval(() => {
  el('conseil').classList.add('cache');
  setTimeout(() => {
    conseil = (conseil + 1) % CONSEILS.length;
    el('conseil').textContent = CONSEILS[conseil];
    el('conseil').classList.remove('cache');
  }, 400);
}, DUREE_CONSEIL);

addEventListener('resize', redimensionner);
redimensionner();
requestAnimationFrame(boucle);

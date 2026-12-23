<p align="center"><img src="images/joqer.png" alt="Joqer, base FiveM et panel web" width="820"></p>

Joqer est une base de serveur FiveM roleplay en français, prête à jouer, avec son propre framework. Presque tout se règle sans toucher au code, depuis le [panel web Joqer](https://github.com/0qjr/joqer-panel).

https://github.com/user-attachments/assets/a77d06ed-a50e-4118-9fd7-7ea0b8b57358

## Ce qu'il y a dedans

| | |
| --- | --- |
| **Personnages** | création, plusieurs personnages par joueur, tenues, coiffeur, carte d'identité, faim et soif |
| **Économie** | banque, factures, entreprises, superettes, concessionnaire, LS Custom |
| **Objets** | inventaire, coffres, armes, fabrication |
| **Véhicules** | garages, clés, personnalisation |
| **Propriétés** | achat, location, clés, garde-robe |
| **Services** | police, prison, médecins, appels |
| **Activités** | métiers légaux, récolte, tournées, territoires et illégal |
| **Communication** | voix de proximité, radio, chat et `/me` |
| **Staff** | menu d'administration, reports, sanctions, rangs, journal, webhooks Discord |

- 239 réglages répartis en 31 sections, contrôlés avant d'être appliqués.
- Une API pour brancher vos scripts, sans leur ouvrir tout le framework : voir [API.md](API.md).
- Une copie de la base de données à chaque démarrage.

## À vos couleurs

Les menus sont noirs par défaut. Le fond, le reflet, la ligne choisie et le texte se changent dans le panel, page Réglages, Couleurs des menus. Le nom, le logo et la couleur des boutons se règlent dans Identité.

![Le menu principal en noir, en bleu et en vert](images/menus.png)

## Installer sur Windows

Il vous faut une clé Cfx.re gratuite, [FXServer](https://docs.fivem.net/docs/server-download/) (build 12913 ou plus, testé avec 38435) et MariaDB. Les scripts utilisent par défaut celui de [XAMPP](https://www.apachefriends.org/fr/).

1. Téléchargez ce dépôt, puis extrayez FXServer dans `joqer-base\server\` :

   ```powershell
   git clone https://github.com/0qjr/joqer-base.git
   ```

2. Créez la base de données. Le script crée aussi le fichier `.env`, avec un mot de passe unique :

   ```powershell
   powershell -ExecutionPolicy Bypass -File outils\installer-base.ps1
   ```

3. Dans `.env`, remplissez `CFX_LICENSE_KEY` avec votre [clé Cfx.re](https://portal.cfx.re/servers/registration-keys).
4. Lancez `start.bat`, puis connectez-vous depuis FiveM à `localhost:30120`.

La base de données tourne sur le port 3307, avec ses fichiers dans `.local\`. Elle ne touche à aucune autre base de votre PC.

### Devenir owner

Mettez votre licence dans `JOQER_OWNERS` (fichier `.env`), ou tapez ceci dans la console du serveur après une première connexion :

```
joqer:perm <id du personnage ou licence> owner
```

### Ajouter le panel

Placez [joqer-panel](https://github.com/0qjr/joqer-panel) à côté du dossier `joqer-base` et suivez son README. Il lance le serveur à la place de `start.bat` : n'ouvrez pas les deux en même temps.

## Maps, musiques et vidéo

![Écran de chargement](images/chargement.png)

Le dépôt ne contient ni map ni musique de chargement.

- **Maps** : mettez-les dans `server-data\resources\[maps]\`, puis ajoutez la ligne `ensure [maps]` dans `server-data\local.cfg`.
- **Musiques de chargement** : des fichiers `.ogg` dans `server-data\resources\[core]\joqer\loading\musiques\`, avec leurs titres dans `config\identite.lua`.
- **Vidéo de chargement** : dans le panel, page Réglages, Identité, collez l'adresse https d'un fichier mp4 (H.264) ou webm. Elle remplace l'écran Joqer au redémarrage suivant. Sans panel, c'est `JoqerConfig.Chargement.Video` dans `config\identite.lua`. Si le lien ne répond pas, l'écran Joqer revient. Les liens Discord expirent au bout de 24 heures.

Certaines positions (concessionnaire, garages, métiers) ont été placées avec des maps ajoutées. Sans elles, un point peut tomber dans un bâtiment fermé. Déplacez-le depuis le panel ou dans `config\`.

## Régler le serveur

| Quoi | Où |
| --- | --- |
| Valeurs par défaut | `server-data\resources\[core]\joqer\config\` |
| Nom, couleur et logo | `joqer_nom`, `joqer_couleur`, `joqer_logo_url` et `joqer_logo_zoom` dans `server.cfg` |
| Couleurs des menus | table `Couleurs` de `config\menus.lua` |
| Valeurs propres à un serveur | `joqer\data\public.json` et `joqer\data\prive.json`, écrits par le panel |
| Commandes de chaque rang (`user`, `helper`, `moderator`, `admin`, `owner`) | table `Rangs` de `config\admin.lua` |
| Réglages propres à une machine | `server-data\local.cfg`, hors du dépôt |
| Nom affiché dans la liste FiveM | [Cfx Portal](https://portal.cfx.re) |

`joqer\schema.json` décrit chaque réglage : nom, type, limites et valeur par défaut. Après un changement dans `config\`, tapez `joqer:schema` dans la console, puis recopiez `Joqer_donnees\schema.json` dans `joqer\`.

En ligne, mettez l'adresse publique du serveur dans `joqer_upload_public` : c'est là que les joueurs vont chercher les photos.

## Sauvegardes et journal

- `start.bat` copie la base de données dans `sauvegardes\` et garde les 15 dernières copies.
- Copie à la demande :

  ```powershell
  powershell -ExecutionPolicy Bypass -File outils\sauvegarder.ps1 -Nom mon-repere
  ```

- Retour en arrière, serveur fermé. L'état actuel est copié avant d'être remplacé :

  ```powershell
  powershell -ExecutionPolicy Bypass -File outils\restaurer.ps1
  ```

Le journal du jeu et les photos des joueurs vont dans `server-data\resources\[loueur]\Joqer_donnees`.

Ne publiez jamais `.env`, `server-data\secrets.cfg`, `.local\` ni `sauvegardes\` : ils contiennent vos clés et les données de vos joueurs. Le `.gitignore` les écarte déjà.

## Organisation

```
outils/                     scripts d'installation et de sauvegarde
sql/joqer.sql               base de données de départ
server-data/server.cfg      configuration du serveur
server-data/resources/
  [core]/joqer              le framework et l'interface en jeu
  [core]/Joqer_bridge       lien avec le panel
  [core]/oxmysql            accès à la base de données
  [core]/screencapture      captures d'écran
  [loueur]/Joqer_donnees    journal et photos
```

## Licence

MIT pour le code écrit pour Joqer, voir [LICENSE](LICENSE). Une partie du projet vient d'ailleurs et garde ses propres droits : la liste est dans [LICENCES-TIERCES.md](LICENCES-TIERCES.md).

Joqer n'est lié ni à Rockstar Games, ni à Take-Two Interactive, ni à Cfx.re.

# Accès pour les scripts

Un script ajouté sur le serveur parle à la base avec `exports.joqer:<Fonction>(...)`. Il n'a accès à rien d'autre : `GetCore` lui est refusé.
Les dons et retraits d'argent ou d'objets sont écrits dans le journal avec le nom de la ressource. Réglages : `config/api.lua`.

## Côté serveur

| Fonction | Renvoie |
|---|---|
| `EstCharge(source)` | vrai si le joueur joue un personnage |
| `Joueurs()` | la liste des `source` qui jouent un personnage |
| `Joueur(source)` | `{ source, personnage, prenom, nom, rang, especes, banque, mort, groupes }` ou `nil` |
| `ARang(source, rang)` | vrai si le joueur a ce rang de staff ou plus : `helper`, `moderator`, `admin`, `owner` |
| `Groupe(source, id ou étiquette)` | `{ id, nom, tag, type, grade, niveau, service, patron }` ou `nil` |
| `EnService(source, id ou étiquette)` | vrai si le joueur est en service dans ce groupe |
| `APermission(source, permission, enService)` | vrai si un de ses groupes lui donne la permission, par exemple `knowledge.police` |
| `EstVip(source, offre)` | vrai si le joueur a une offre VIP, ou l'offre indiquée |
| `Argent(source, compte)` | le montant. `compte` : `cash` ou `bank` |
| `DonnerArgent(source, compte, montant, motif)` | vrai si c'est fait |
| `RetirerArgent(source, compte, montant, motif)` | vrai si c'est fait, faux si le joueur n'a pas assez |
| `ObjetExiste(nom)` | vrai si l'objet existe |
| `NombreObjet(source, nom)` | la quantité dans le sac |
| `DonnerObjet(source, nom, quantité, motif)` | vrai si c'est fait, faux si le sac est plein |
| `RetirerObjet(source, nom, quantité, motif)` | vrai si c'est fait |
| `ObjetUtilisable(nom, fonction)` | appelle `fonction(source, nom)` quand un joueur utilise l'objet |
| `Notifier(source, message, genre)` | `genre` : `info`, `success` ou `error` |

Évènements serveur à écouter : `joqer:api:personnageCharge (source, personnage)` et `joqer:api:personnageQuitte (source, personnage)`.

## Côté joueur

`EstCharge()`, `Notifier(message, genre, durée)`, `Aide(message)`.

## Exemple

```lua
RegisterCommand('cafe', function(source)
    if not exports.joqer:RetirerArgent(source, 'cash', 5, 'café') then
        return exports.joqer:Notifier(source, 'Pas assez d\'argent.', 'error')
    end
    exports.joqer:DonnerObjet(source, 'coffee', 1, 'café')
end)
```

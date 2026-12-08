# CineApp

CineApp est une application de gestion de cinéma. Elle a pour but de couvrir le quotidien d'une salle de cinéma :
de la constitution du catalogue de films jusqu'à la réservation des places par les spectateurs.

## Ce que fera l'application

- **Catalogue de films** : ajouter les films exploités par le cinéma (titre, durée, classification),
  puis les retirer lorsqu'ils ne sont plus à l'affiche.
- **Salles** : décrire les salles du cinéma et leur plan de sièges.
- **Séances** : programmer un film dans une salle à un horaire donné.
- **Réservations** : permettre aux spectateurs de choisir une séance, de voir les sièges encore libres
  et de réserver leurs places, sans qu'un même siège puisse être vendu deux fois.

Le projet démarre par le catalogue de films ; les autres fonctionnalités seront précisées au fil du développement.

## Un projet d'apprentissage

CineApp est aussi un terrain d'apprentissage de la **Clean Architecture** et du **Domain-Driven Design** :
le code est organisé autour du métier du cinéma, chaque domaine (films, séances, réservations…) restant
indépendant des autres et des choix techniques. L'organisation du code est décrite dans
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Technique

Java 21, Spring Boot 4, Spring Data JPA, PostgreSQL 16, Docker.

### Lancer le projet avec Docker

1. Créer la configuration locale à partir du modèle, puis adapter les valeurs :
   ```bash
   cp .env.example .env
   ```
2. Démarrer la base PostgreSQL et le backend :
   ```bash
   docker compose up --build
   ```
   L'API est disponible sur http://127.0.0.1:8080 et la base sur `127.0.0.1:5432`.
3. Arrêter les conteneurs : `docker compose down` (ajouter `-v` pour effacer aussi les données).

> PostgreSQL n'applique les identifiants du `.env` qu'à la création de son volume. Après un changement
> de mot de passe, réinitialiser la base avec `docker compose down -v`.

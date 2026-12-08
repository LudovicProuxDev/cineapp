# Architecture de CineApp — Clean Architecture & DDD

Ce document décrit l'organisation du code de CineApp et les règles à respecter.
Stack : Java 21, Spring Boot 4, Spring Data JPA.
Le contexte **`film`** servira d'exemple pour montrer, couche par couche, comment une fonctionnalité est construite.

---

## Sommaire

1. [Principes](#1-principes)
2. [Découpage en bounded contexts](#2-découpage-en-bounded-contexts)
3. [Structure d'un bounded context](#3-structure-dun-bounded-context)
4. [Exemple : le contexte `film`](#4-exemple--le-contexte-film)
5. [Le package `shared`](#5-le-package-shared)
6. [Conventions](#6-conventions)
7. [Règles d'architecture vérifiées (ArchUnit)](#7-règles-darchitecture-vérifiées-archunit)
8. [Stratégie de tests](#8-stratégie-de-tests)
9. [Accès concurrents et verrou optimiste](#9-accès-concurrents-et-verrou-optimiste)

---

## 1. Principes

| Principe | Ce que cela signifie dans CineApp |
|---|---|
| **Le métier au centre** | Les règles du cinéma (un film retiré n'est plus programmable, un siège n'est vendu qu'une fois…) vivent dans la couche `domain`, en Java pur. |
| **Les dépendances pointent vers le domaine** | `interfaces` → `application` → `domain` ← `infrastructure`. Le domaine ne connaît ni Spring, ni JPA, ni HTTP. |
| **Ports & adaptateurs** | Le domaine déclare ce dont il a besoin sous forme d'interfaces (*ports*) ; l'infrastructure fournit les implémentations (*adaptateurs*). |
| **Le domaine ignore la persistance** | Les entités du domaine ne portent aucune annotation JPA. L'infrastructure a ses propres entités JPA et un mapper convertit l'un en l'autre (équivalent d'un mapping Doctrine en XML). |
| **Le découpage suit le métier** | Le code est d'abord rangé par **bounded context** (`film`, `seance`, `reservation`…), puis par couche. |
| **Les règles sont vérifiées** | Les tests ArchUnit font échouer le build si une dépendance interdite apparaît. |

```
                ┌──────────────────────────────────────────┐
                │               interfaces                 │  REST, console, consommateurs de messages
                │   ┌──────────────────────────────────┐   │
                │   │           application            │   │  cas d'utilisation, DTO, transactions
                │   │   ┌──────────────────────────┐   │   │
                │   │   │          domain          │   │   │  entités, value objects, règles métier,
                │   │   │                          │   │   │  interfaces des repositories (ports)
                │   │   └──────────────────────────┘   │   │
                │   └──────────────────────────────────┘   │
                └──────────────────────────────────────────┘
                     infrastructure  ──implémente──►  ports du domaine
                     (JPA, clients HTTP, publication de messages)
```

---

## 2. Découpage en bounded contexts

Un **bounded context** est un périmètre métier cohérent, avec son propre vocabulaire et ses propres règles.
Dans le code, **un bounded context = un package** directement sous `fr.ludovicprouxdev.cineapp`.

```
fr.ludovicprouxdev.cineapp
├── CineappApplication.java
├── shared/          ← éléments communs à tous les contextes (voir §5)
├── film/            ← catalogue des films (contexte d'exemple de ce document)
├── salle/           ← (piste) salles et plans de sièges
├── seance/          ← (piste) programmation des séances
└── reservation/     ← (piste) réservation des sièges
```

Seul `film` est décidé. Les autres contextes sont des pistes : ils seront définis et ajoutés au fur et à mesure des fonctionnalités.

**Règle d'or : un contexte n'utilise jamais les classes d'un autre contexte.** Pour collaborer, les contextes :

- se référencent **par identifiant** : une séance connaît l'`id` (entier) de son film, pas l'objet `Film` ;
- échangent des **événements** (ex. « film retiré », « séance annulée ») ;
- ou passent par un **port anti-corruption** : le contexte appelant déclare une interface dans son propre
  vocabulaire, et un adaptateur la traduit vers l'autre contexte.

---

## 3. Structure d'un bounded context

Chaque contexte suit **exactement** la même structure :

```
<contexte>/
├── application/                 ← orchestre les cas d'utilisation
│   ├── dto/                       commandes (entrées) et DTO (sorties)
│   ├── port/                      ports sortants non métier (ex. publication de messages)
│   └── service/                   un service = un cas d'utilisation
├── domain/                      ← le métier, en Java pur
│   ├── entity/                    entités et agrégats
│   ├── valueobject/               value objects (records immuables)
│   ├── enums/                     énumérations métier ("enum" est un mot réservé Java)
│   ├── exception/                 exceptions métier
│   ├── repository/                interfaces des repositories (ports)
│   └── service/                   services de domaine (règles impliquant plusieurs entités)
├── infrastructure/              ← adaptateurs SORTANTS : ce que l'application appelle
│   ├── persistence/               JPA : entités de persistance, mappers, adaptateurs de repository
│   ├── http/                      clients d'API externes
│   └── messaging/                 publication de messages
└── interfaces/                  ← adaptateurs ENTRANTS : ce qui déclenche l'application
    ├── api/
    │   ├── controller/            contrôleurs REST
    │   ├── request/               corps des requêtes HTTP (+ validation)
    │   └── response/              corps des réponses HTTP
    ├── console/                   commandes en ligne de commande
    └── messaging/                 consommation de messages
```

> **Entrant ou sortant ?** Pour un même sujet technique, la **réception** va dans `interfaces`
> (un contrôleur, un consommateur de messages) et l'**émission** va dans `infrastructure`
> (un repository, un client HTTP, un producteur de messages).

On ne crée un sous-package que lorsqu'il a du contenu : un contexte sans console n'a pas de `interfaces/console/`.

### Rôle et dépendances autorisées de chaque couche

| Couche | Contient | Peut dépendre de |
|---|---|---|
| `domain` | Entités, value objects, énumérations, exceptions, interfaces de repository, services de domaine | `java.*`, `shared.domain` |
| `application` | Services applicatifs (cas d'utilisation), commandes, DTO, ports sortants | `domain`, `shared`, et **uniquement** `@Service` / `@Transactional` de Spring |
| `infrastructure` | Implémentations des ports : JPA, clients HTTP, producteurs de messages | `domain`, `application`, `shared`, frameworks |
| `interfaces` | Contrôleurs, requêtes/réponses HTTP, commandes console, consommateurs de messages | `application`, `shared`, frameworks — **pas** `domain` |

---

## 4. Exemple : le contexte `film`

Cette partie sera rédigée au démarrage du développement : elle décrira, couche par couche, la construction
du contexte `film`.

---

## 5. Le package `shared`

`shared` regroupe ce qui est **commun à tous les contextes**. Il doit rester **petit** : uniquement
des briques techniques transverses et, très rarement, un value object vraiment universel (ex. `Montant`).
Une classe métier propre à un contexte n'a rien à faire ici.

```
shared/
├── domain/
│   └── exception/
│       ├── DomainException.java              exception de base de toutes les règles métier
│       └── ElementIntrouvableException.java  élément demandé inexistant (abstraite)
└── interfaces/
    └── api/
        └── GestionnaireErreursApi.java       traduction des exceptions en réponses HTTP
```

`GestionnaireErreursApi` (`@RestControllerAdvice`) renvoie les erreurs au format standard **ProblemDetail**
(RFC 9457). Spring choisit le gestionnaire **le plus spécifique** : par exemple, une `FilmIntrouvableException`
donnera une 404 et une `FilmDejaRetireException` une 422.

| Exception | Statut HTTP |
|---|---|
| Erreur de validation de la requête (`@Valid`) | 400 Bad Request |
| `ElementIntrouvableException` et ses sous-classes | 404 Not Found |
| Accès concurrent (verrou optimiste) | 409 Conflict |
| `DomainException` et ses sous-classes | 422 Unprocessable Content |

---

## 6. Conventions

- **Langue** : packages et suffixes techniques en anglais (`...Service`, `...Dto`, `...Repository`) ;
  classes, méthodes métier, commentaires et Javadoc en français (`Film`, `Seance`, `retirer()`).
- **Nommage** : cas d'utilisation `<Verbe><Objet>Service`, commande `<Verbe><Objet>Command`,
  identifiant `<Entité>Id`, exception nommée d'après la règle violée (`FilmDejaRetireException`).
- **Identifiants** : un `Integer` encapsulé dans `<Entité>Id`, attribué par la base de données (auto-incrément).
  Entre contextes, on ne transmet que l'identifiant.
- **Types** : classes enveloppes (`Integer`, `Boolean`…) plutôt que types primitifs ; on vérifie les `null`
  et on compare avec `equals()`, jamais `==`.
- **Visibilité** : les détails d'implémentation (`...JpaEntity`, `...Mapper`, `...Adapter`, contrôleurs) sont package-private.
- **Divers** : injection par constructeur, pas de setters dans le domaine, Lombok uniquement dans `infrastructure`.

---

## 7. Règles d'architecture vérifiées (ArchUnit)

Les règles ci-dessous seront codées dans un test (`ArchitectureTest`). Une violation fait **échouer le build**,
avec un message indiquant la classe fautive.

| # | Règle |
|---|---|
| R1 | Le `domain` ne dépend que de `java.*` et du `domain` (le sien et `shared.domain`). |
| R2 | L'`application` ne dépend ni de `infrastructure`, ni de `interfaces` ; de Spring, seuls `@Service` et `@Transactional` sont autorisés. |
| R3 | Les `interfaces` ne dépendent pas du `domain` (seul le gestionnaire d'erreurs de `shared` connaît les exceptions métier). |
| R4 | Rien ne dépend de `infrastructure` ni de `interfaces`. |
| R5 | Un bounded context ne dépend d'aucun autre ; seul `shared` est commun. |
| R6 | Lombok n'est utilisé que dans `infrastructure`. |

---

## 8. Stratégie de tests

L'architecture en couches permet de tester chaque niveau **isolément** et **rapidement**.

| Couche | Ce qu'on teste | Comment | Spring ? |
|---|---|---|---|
| `domain` | Règles métier : `Film.retirer()` deux fois → exception ; `new Duree(0)` → exception | JUnit + AssertJ | Non |
| `application` | Orchestration : le film est bien chargé, modifié, enregistré | JUnit avec un **faux repository en mémoire** (`FilmRepositoryEnMemoire implements FilmRepository`) | Non |
| `infrastructure` | Mapping, attribution de l'identifiant et requêtes réelles | `@DataJpaTest` (vraie base de données) | Oui |
| `interfaces` | Codes HTTP, format JSON, validation | `@WebMvcTest` avec services simulés | Oui |
| Architecture | Règles R1 à R6 | ArchUnit | Non |

L'essentiel des tests porte sur le **domaine** et l'**application** : ce sont les plus nombreux,
les plus rapides, et ceux qui protègent le métier.
Les tests reprennent la même arborescence que le code (ex. `film/domain/entity/FilmTest.java`).

---

## 9. Accès concurrents et verrou optimiste

**Le problème.** Deux utilisateurs lisent la même donnée, la modifient chacun de leur côté, puis
enregistrent : la seconde écriture écrase la première sans le savoir (*mise à jour perdue*).
Exemple : Alice et Bruno réservent en même temps la dernière place d'une séance.

**Le verrou optimiste.** Une colonne `version` est incrémentée à chaque modification. À l'écriture,
Hibernate ajoute la condition « la version est toujours celle que j'ai lue ». Si quelqu'un est passé
entre-temps, aucune ligne n'est modifiée : Hibernate lève une exception, traduite en HTTP 409.
Côté JPA, il suffit d'un attribut `version` annoté `@Version` dans l'entité JPA.

**La difficulté avec un domaine séparé de JPA.** Si l'adaptateur créait une entité JPA neuve à chaque
sauvegarde, la version serait perdue (et Spring Data, voyant une version nulle, tenterait même un `INSERT`).
Deux stratégies, choisies **agrégat par agrégat** :

| Stratégie | Principe | Utilisée pour |
|---|---|---|
| **1. L'adaptateur met à jour l'entité chargée** | `sauvegarder()` recharge l'entité JPA et y recopie l'état (ce que fera `FilmRepositoryAdapter`). Hibernate garde la version lue au début de la transaction. Le domaine reste pur. | Agrégats peu concurrents : `Film` (modifié par un administrateur) |
| **2. Le domaine transporte la version** | L'agrégat possède un attribut `version`, lu en base et rendu tel quel à la sauvegarde. Protège aussi les conflits entre deux requêtes HTTP. | Agrégats très concurrents : la réservation |


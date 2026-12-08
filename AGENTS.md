# AGENTS.md — CineApp

Application de gestion de cinéma. Projet personnel d'apprentissage de la **Clean Architecture** et du
**Domain-Driven Design** en Java : comprendre chaque choix compte plus qu'avancer vite.

## Stack

- Java 21, Spring Boot 4, Gradle (wrapper `./gradlew`)
- Spring Web MVC, Spring Data JPA, Bean Validation, springdoc-openapi
- PostgreSQL 16, Docker Compose
- Spring Security : **désactivé pour l'instant** (dépendances commentées dans `build.gradle`), il sera réactivé
  avec l'authentification. Ne pas l'utiliser ni le réactiver sans demande.
- Lombok (uniquement dans `infrastructure`)

## Commandes

- Compiler et tester : `./gradlew build`
- Lancer les tests : `./gradlew test`
- Lancer un test précis : `./gradlew test --tests 'fr.ludovicprouxdev.cineapp.film.domain.entity.FilmTest'`
- Démarrer la base et le backend : `docker compose up --build -d` (API sur http://127.0.0.1:8080,
  Swagger UI sur http://127.0.0.1:8080/swagger-ui.html, base sur `127.0.0.1:5432`)
- Arrêter : `docker compose down` (`-v` efface aussi les données)
- Les identifiants de la base sont dans `.env` (non versionné, modèle : `.env.example`)

## État du projet

- Le développement n'a pas commencé : seul `CineappApplication` existe.
- Premier bounded context prévu : `film`. Les autres (`salle`, `seance`, `reservation`) sont des pistes non validées.
- La connexion à la base n'est fournie que par Docker Compose (variables `SPRING_DATASOURCE_*`) :
  `application.properties` n'en contient pas, donc `./gradlew bootRun` et le test `CineappApplicationTests.contextLoads`
  échouent en dehors des conteneurs.

## Architecture

La référence est `docs/ARCHITECTURE.md` : la lire avant de créer ou déplacer des classes. Résumé :

- **Un bounded context = un package** sous `fr.ludovicprouxdev.cineapp`, avec quatre couches :
  `domain`, `application`, `infrastructure` (adaptateurs sortants), `interfaces` (adaptateurs entrants).
- **Dépendances** : `interfaces` → `application` → `domain` ← `infrastructure`.
  - `domain` : Java pur, aucune dépendance à Spring, JPA ou Lombok.
  - `application` : de Spring, seuls `@Service` et `@Transactional` sont autorisés.
  - `interfaces` : ne dépend pas de `domain`, uniquement de `application`.
- **Isolation** : un contexte n'importe jamais les classes d'un autre contexte (identifiant, événement ou port anti-corruption).
  Seul `shared` est commun, et il reste minimal.
- **Persistance** : les entités du domaine n'ont aucune annotation JPA. Dans `infrastructure/persistence` :
  `<Agrégat>JpaEntity`, `<Agrégat>Mapper`, `<Agrégat>RepositoryAdapter` (package-private) qui implémente
  l'interface de repository déclarée dans `domain/repository`.
- **Exceptions métier** : héritent de `DomainException` (`shared`) ; elles sont traduites en HTTP par un
  `@RestControllerAdvice` commun.

## Conventions

- **Langue** : packages et suffixes techniques en anglais ; classes métier, méthodes métier, commentaires
  et Javadoc en français (`Film`, `Seance`, `retirer()`).
- **Nommage** : cas d'utilisation `<Verbe><Objet>Service` avec une méthode `executer(...)`, commande
  `<Verbe><Objet>Command`, identifiant `<Entité>Id`, exception nommée d'après la règle violée.
- **Identifiants** : `Integer` encapsulé dans un record `<Entité>Id`, attribué par la base (auto-incrément).
- **Types** : classes enveloppes (`Integer`, `Boolean`, `Long`) plutôt que types primitifs ; vérifier les `null`,
  comparer avec `equals()`, jamais `==`.
- **Domaine** : constructeur privé, fabrique métier (`ajouter(...)`) et fabrique de rechargement
  (`reconstituer(...)`), pas de setters, value objects en `record`.
- Injection par constructeur uniquement.

## Tests

- Les tests reprennent l'arborescence du code (`src/test/java/.../film/domain/entity/FilmTest.java`).
- `domain` et `application` : JUnit + AssertJ, sans Spring, avec des repositories en mémoire.
- `infrastructure` : `@DataJpaTest` ; `interfaces` : `@WebMvcTest`.
- Les règles d'architecture seront vérifiées par ArchUnit (`ArchitectureTest`).

## Façon de travailler

- **Discuter avant de coder** : présenter les options, leurs avantages et inconvénients, une recommandation,
  et attendre la validation avant de créer des fichiers ou de prendre une décision d'architecture.
- Avancer petit à petit, en commençant par le domaine, en expliquant les notions Java/Spring/DDD rencontrées.
- Mettre à jour `docs/ARCHITECTURE.md` quand une décision d'architecture change.
- **Git** : commits directement sur `main`, messages en français ; ne jamais pousser sans demande explicite.

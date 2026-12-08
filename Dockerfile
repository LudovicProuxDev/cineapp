# syntax=docker/dockerfile:1

# ---------- Étape 1 : compilation ----------
# JDK complet pour compiler avec le wrapper Gradle du projet.
FROM eclipse-temurin:21-jdk-noble AS build
WORKDIR /workspace

# Wrapper et configuration Gradle d'abord : cette couche reste en cache tant qu'ils ne changent pas.
COPY gradlew settings.gradle build.gradle ./
COPY gradle ./gradle

# Sources ensuite. Les tests ne sont pas lancés ici : ils s'exécutent hors de l'image.
COPY src ./src

# Le cache Gradle (dépendances téléchargées) est conservé entre deux builds.
RUN --mount=type=cache,target=/root/.gradle \
    ./gradlew bootJar --no-daemon \
 && cp build/libs/*.jar application.jar

# Découpe le JAR en couches (dépendances / application) pour un meilleur cache Docker.
RUN java -Djarmode=tools -jar application.jar extract --layers --destination extracted

# ---------- Étape 2 : exécution ----------
# JRE seul : image plus légère, sans outils de compilation.
FROM eclipse-temurin:21-jre-noble
WORKDIR /application

# L'application ne tourne pas en root.
RUN useradd --system --uid 1001 --no-create-home spring
USER spring

# Des couches qui changent le moins souvent à celles qui changent le plus.
COPY --from=build /workspace/extracted/dependencies/ ./
COPY --from=build /workspace/extracted/spring-boot-loader/ ./
COPY --from=build /workspace/extracted/snapshot-dependencies/ ./
COPY --from=build /workspace/extracted/application/ ./

# La JVM adapte sa mémoire à la limite du conteneur.
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75"

EXPOSE 8080
ENTRYPOINT ["java", "-jar", "application.jar"]

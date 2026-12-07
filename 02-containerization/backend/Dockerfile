# =========================
# Build
# =========================
FROM maven:3.10.0-eclipse-temurin-27 AS builder

WORKDIR /app

COPY 01-application/backend/pom.xml .

RUN mvn dependency:go-offline -B

COPY 01-application/backend/src ./src

RUN mvn clean package

# =========================
# Production runtime
# =========================
FROM eclipse-temurin:17-jre-noble

WORKDIR /app

COPY --from=builder \
    /app/target/baba-app-backend-0.0.1-SNAPSHOT.jar \
    app.jar

EXPOSE 8080

USER 65532:65532
ENTRYPOINT ["java"]
CMD ["-jar", "app.jar"]
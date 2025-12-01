FROM eclipse-temurin:17-jre-alpine

WORKDIR /app

COPY target/scala-3.3.3/pekko-http-server-assembly-1.0.jar app.jar

EXPOSE 8080

CMD ["java", "-Xmx512m", "-Xms512m", "-jar", "app.jar"]


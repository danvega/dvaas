# The image Railway builds and runs.
#
# Two stages. The first has the JDK and Maven and builds the jar. The second has only a JRE and
# the jar's layers, and runs as a user that isn't root.

FROM eclipse-temurin:26-jdk-noble AS build
WORKDIR /build

# The dependencies get a layer of their own, so a code change doesn't download them all again.
COPY mvnw pom.xml ./
COPY .mvn .mvn
RUN ./mvnw --batch-mode --quiet dependency:go-offline

COPY src/main src/main
RUN ./mvnw --batch-mode --quiet -Dmaven.test.skip=true package \
	&& cp target/dvaas-*.jar application.jar \
	&& java -Djarmode=tools -jar application.jar extract --layers --destination extracted


FROM eclipse-temurin:26-jre-noble

RUN groupadd --system --gid 10001 dvaas \
	&& useradd --system --uid 10001 --gid dvaas --no-create-home --shell /usr/sbin/nologin dvaas

WORKDIR /app
COPY --from=build /build/extracted/dependencies/ ./
COPY --from=build /build/extracted/spring-boot-loader/ ./
COPY --from=build /build/extracted/snapshot-dependencies/ ./
COPY --from=build /build/extracted/application/ ./

USER dvaas

ENV JAVA_OPTS="-Xmx512m -XX:+ExitOnOutOfMemoryError"

# Railway sets PORT and the http profile listens on it. 8080 when nothing is set.
EXPOSE 8080

# exec, so the JVM is process 1 and gets Railway's SIGTERM.
ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar application.jar"]

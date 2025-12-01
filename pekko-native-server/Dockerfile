# マルチステージビルド
# Stage 1: sbtでfat jarをビルド
FROM eclipse-temurin:17-jdk AS jar-builder

WORKDIR /build

# sbtのインストール
RUN curl -L https://github.com/sbt/sbt/releases/download/v1.9.7/sbt-1.9.7.tgz | tar xz -C /usr/local
ENV PATH="/usr/local/sbt/bin:${PATH}"

COPY build.sbt .
COPY project project/
COPY src src/

# fat jarをビルド
RUN sbt assembly

# Stage 2: トレースエージェントでメタデータを収集
FROM ghcr.io/graalvm/graalvm-community:17 AS trace-collector

WORKDIR /build

# curlとprocpsをインストール
RUN microdnf install -y curl procps-ng && microdnf clean all

# JARをコピー
COPY --from=jar-builder /build/target/scala-3.3.3/pekko-native-server-assembly-1.0.jar app.jar

# トレースエージェントでアプリを実行してメタデータを収集
# config-write-period-secs で定期的にファイルを書き込む
RUN mkdir -p /build/native-config && \
    java -agentlib:native-image-agent=config-output-dir=/build/native-config,config-write-period-secs=5,config-write-initial-delay-secs=3 \
    -jar app.jar & \
    APP_PID=$! && \
    sleep 10 && \
    echo "=== Testing health endpoint ===" && \
    curl -s http://localhost:8080/health && \
    echo "" && \
    sleep 8 && \
    echo "=== Stopping application ===" && \
    kill $APP_PID || true && \
    sleep 3 && \
    echo "=== Generated config files ===" && \
    ls -la /build/native-config/ && \
    echo "=== reflect-config.json (first 100 lines) ===" && \
    head -100 /build/native-config/reflect-config.json

# Stage 3: GraalVM Native Imageでビルド
FROM ghcr.io/graalvm/native-image:ol9-java17-22 AS native-builder

WORKDIR /build

# sbtのインストール
RUN microdnf install -y findutils && \
    curl -L https://github.com/sbt/sbt/releases/download/v1.9.7/sbt-1.9.7.tgz | tar xz -C /usr/local
ENV PATH="/usr/local/sbt/bin:${PATH}"

# ビルドファイルをコピー
COPY build.sbt .
COPY project project/
COPY src src/

# 自動収集したメタデータをコピー
COPY --from=trace-collector /build/native-config/ /build/src/main/resources/META-INF/native-image/

# Native Imageをビルド
RUN sbt nativeImage

# Stage 4: 実行用の軽量イメージ
FROM oraclelinux:9-slim

WORKDIR /app

# Native Imageバイナリをコピー
COPY --from=native-builder /build/target/native-image/pekko-native-server .

EXPOSE 8080

CMD ["./pekko-native-server"]

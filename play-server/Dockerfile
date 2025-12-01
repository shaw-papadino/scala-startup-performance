FROM eclipse-temurin:17-jre-alpine

WORKDIR /app

# Play Framework の起動スクリプトが bash を必要とするためインストール
RUN apk add --no-cache bash

COPY target/universal/play-server-1.0.zip .

RUN unzip play-server-1.0.zip && \
    rm play-server-1.0.zip && \
    chmod +x play-server-1.0/bin/play-server

EXPOSE 9000

CMD ["./play-server-1.0/bin/play-server", \
     "-Dhttp.port=9000", \
     "-J-Xmx512m", \
     "-J-Xms512m"]

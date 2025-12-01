# Scala HTTPサーバー起動時間ベンチマーク - 実装指示書

## プロジェクト概要

ScalaのHTTPサーバーライブラリ（Play Framework、Pekko HTTP、Pekko HTTP + GraalVM Native Image）の起動時間を測定するベンチマークシステムを実装してください。

## 目的

各ライブラリの起動時間を客観的に比較し、統計データを収集する。

## 技術スタック

- **言語**: Scala 3.x
- **ビルドツール**: sbt 1.9.x
- **コンテナ**: Docker
- **測定対象**:
  - Play Framework 3.0.8
  - Pekko HTTP 1.3.0 (JVM)
  - Pekko HTTP 1.3.0 (GraalVM Native Image)

## ディレクトリ構成

```
startup-benchmark/
├── README.md
├── .gitignore
├── measure.sh                    # 測定スクリプト
├── play-server/
│   ├── build.sbt
│   ├── Dockerfile
│   ├── project/
│   │   └── plugins.sbt
│   ├── conf/
│   │   ├── application.conf
│   │   └── routes
│   └── app/
│       └── controllers/
│           └── HealthController.scala
├── pekko-http-server/
│   ├── build.sbt
│   ├── Dockerfile
│   ├── project/
│   │   └── plugins.sbt
│   └── src/
│       └── main/
│           └── scala/
│               └── PekkoHttpServer.scala
└── pekko-native-server/
    ├── build.sbt
    ├── Dockerfile
    ├── project/
    │   └── plugins.sbt
    └── src/
        └── main/
            └── scala/
                └── PekkoHttpServer.scala
```

## 実装要件

### 1. Play Framework サーバー

**ファイル**: `play-server/build.sbt`
```sbt
name := "play-server"
version := "1.0"
scalaVersion := "3.x" // 実際の3系のバージョンを記載

lazy val root = (project in file("."))
  .enablePlugins(PlayScala)
  .settings(
    libraryDependencies ++= Seq(
      guice
    )
  )

Universal / javaOptions ++= Seq(
  "-Dpidfile.path=/dev/null",
  "-J-Xmx512m",
  "-J-Xms512m"
)
```

**ファイル**: `play-server/project/plugins.sbt`
```sbt
addSbtPlugin("org.playframework" % "sbt-plugin" % "3.0.1")
```

**ファイル**: `play-server/conf/application.conf`
```hocon
play.http.secret.key = "changeme"
play.filters.enabled = []
play.server.http.port = 9000
```

**ファイル**: `play-server/conf/routes`
```
GET     /health     controllers.HealthController.health()
```

**ファイル**: `play-server/app/controllers/HealthController.scala`
```scala
package controllers

import javax.inject._
import play.api.mvc._
import play.api.libs.json.Json

object StartupTimer {
  val startTime: Long = System.currentTimeMillis()
  
  def getElapsedTime: Long = System.currentTimeMillis() - startTime
}

@Singleton
class HealthController @Inject()(val controllerComponents: ControllerComponents) 
  extends BaseController {
  
  def health() = Action {
    Ok(Json.obj(
      "status" -> "ok",
      "framework" -> "Play Framework",
      "startupTimeMs" -> StartupTimer.getElapsedTime
    ))
  }
}
```

**ファイル**: `play-server/Dockerfile`
```dockerfile
FROM eclipse-temurin:17-jre-alpine

WORKDIR /app

COPY target/universal/play-server-1.0.zip .

RUN unzip play-server-1.0.zip && \
    rm play-server-1.0.zip && \
    chmod +x play-server-1.0/bin/play-server

EXPOSE 9000

CMD ["./play-server-1.0/bin/play-server", \
     "-Dhttp.port=9000", \
     "-J-Xmx512m", \
     "-J-Xms512m"]
```

### 2. Pekko HTTP サーバー (JVM)

**ファイル**: `pekko-http-server/build.sbt`
```sbt
name := "pekko-http-server"
version := "1.0"
scalaVersion := "3.x" // 実際の3系のバージョンを記載

val PekkoVersion = "1.3.0"
val PekkoHttpVersion = "1.3.0"

libraryDependencies ++= Seq(
  "org.apache.pekko" %% "pekko-actor-typed" % PekkoVersion,
  "org.apache.pekko" %% "pekko-stream" % PekkoVersion,
  "org.apache.pekko" %% "pekko-http" % PekkoHttpVersion
)

assembly / assemblyMergeStrategy := {
  case PathList("META-INF", "versions", "9", "module-info.class") => MergeStrategy.discard
  case PathList("META-INF", xs @ _*) => MergeStrategy.discard
  case "reference.conf" => MergeStrategy.concat
  case _ => MergeStrategy.first
}

assembly / mainClass := Some("PekkoHttpServer")
```

**ファイル**: `pekko-http-server/project/plugins.sbt`
```sbt
addSbtPlugin("com.eed3si9n" % "sbt-assembly" % "2.1.5")
```

**ファイル**: `pekko-http-server/src/main/scala/PekkoHttpServer.scala`
```scala
import org.apache.pekko.actor.ActorSystem
import org.apache.pekko.http.scaladsl.Http
import org.apache.pekko.http.scaladsl.server.Directives._
import org.apache.pekko.http.scaladsl.model.{ContentTypes, HttpEntity}

import scala.concurrent.ExecutionContextExecutor

object StartupTimer {
  val startTime: Long = System.currentTimeMillis()
  
  def getElapsedTime: Long = System.currentTimeMillis() - startTime
}

object PekkoHttpServer extends App {
  implicit val system: ActorSystem = ActorSystem("pekko-http-system")
  implicit val executionContext: ExecutionContextExecutor = system.dispatcher

  val route =
    path("health") {
      get {
        val json = s"""{"status":"ok","framework":"Pekko HTTP","startupTimeMs":${StartupTimer.getElapsedTime}}"""
        complete(HttpEntity(ContentTypes.`application/json`, json))
      }
    }

  val bindingFuture = Http().newServerAt("0.0.0.0", 8080).bind(route)

  println(s"Server online at http://0.0.0.0:8080/")
  println(s"Startup time: ${StartupTimer.getElapsedTime}ms")
  
  sys.addShutdownHook {
    bindingFuture
      .flatMap(_.unbind())
      .onComplete(_ => system.terminate())
  }
}
```

**ファイル**: `pekko-http-server/Dockerfile`
```dockerfile
FROM eclipse-temurin:17-jre-alpine

WORKDIR /app

// scala-3.xは実際のディレクトリ名を記載
COPY target/scala-3.x/pekko-http-server-assembly-1.0.jar app.jar

EXPOSE 8080

CMD ["java", "-Xmx512m", "-Xms512m", "-jar", "app.jar"]
```

### 3. Pekko HTTP サーバー (Native Image)

**ファイル**: `pekko-native-server/build.sbt`
```sbt
name := "pekko-native-server"
version := "1.0"
scalaVersion := "3.x" // 実際の3系のバージョンを記載

val PekkoVersion = "1.3.0"
val PekkoHttpVersion = "1.3.0"

libraryDependencies ++= Seq(
  "org.apache.pekko" %% "pekko-actor-typed" % PekkoVersion,
  "org.apache.pekko" %% "pekko-stream" % PekkoVersion,
  "org.apache.pekko" %% "pekko-http" % PekkoHttpVersion
)

enablePlugins(NativeImagePlugin)

nativeImageOptions ++= Seq(
  "--no-fallback",
  "--initialize-at-build-time",
  "--install-exit-handlers",
  "-H:+ReportExceptionStackTraces",
  "--allow-incomplete-classpath"
)

assembly / assemblyMergeStrategy := {
  case PathList("META-INF", "versions", "9", "module-info.class") => MergeStrategy.discard
  case PathList("META-INF", xs @ _*) => MergeStrategy.discard
  case "reference.conf" => MergeStrategy.concat
  case _ => MergeStrategy.first
}

assembly / mainClass := Some("PekkoHttpServer")
```

**ファイル**: `pekko-native-server/project/plugins.sbt`
```sbt
addSbtPlugin("com.eed3si9n" % "sbt-assembly" % "2.1.5")
addSbtPlugin("org.scalameta" % "sbt-native-image" % "0.3.4")
```

**ファイル**: `pekko-native-server/src/main/scala/PekkoHttpServer.scala`
- Pekko HTTP (JVM) と同じソースコードを使用

**ファイル**: `pekko-native-server/Dockerfile`
```dockerfile
FROM ghcr.io/graalvm/native-image:ol9-java17-22 AS builder

WORKDIR /build

RUN microdnf install -y findutils && \
    curl -L https://github.com/sbt/sbt/releases/download/v1.9.7/sbt-1.9.7.tgz | tar xz -C /usr/local

ENV PATH="/usr/local/sbt/bin:${PATH}"

COPY build.sbt .
COPY project project/
COPY src src/

RUN sbt nativeImage

FROM alpine:latest

WORKDIR /app

COPY --from=builder /build/target/native-image/pekko-native-server .

RUN apk add --no-cache libstdc++

EXPOSE 8080

CMD ["./pekko-native-server"]
```

### 4. 測定スクリプト

**ファイル**: `measure.sh`

このスクリプトは以下の機能を持つ必要があります：

1. **ビルド機能** (`--build` オプション)
   - 各プロジェクトをsbtでビルド
   - Dockerイメージを作成

2. **測定機能**
   - 各サーバーを指定回数（デフォルト10回）起動
   - プロセス起動から `/health` エンドポイント応答までの時間を測定
   - Dockerコンテナのリソース制限: CPU 2コア、メモリ 512MB

3. **統計計算**
   - 最小値 (Min)
   - 最大値 (Max)
   - 平均値 (Avg)
   - 中央値 (Median)
   - 標準偏差 (StdDev)

4. **測定対象**
   - Play Framework (ポート: 9000)
   - Pekko HTTP JVM (ポート: 8080)
   - Pekko HTTP Native (ポート: 8081)

**スクリプトの要件**:
- Bashで記述
- 色付き出力（成功: 緑、警告: 黄、エラー: 赤）
- タイムアウト処理（30秒）
- 各測定間に1秒の待機時間
- エラーハンドリング

**測定方法**:
```bash
# 時間測定
start=$(date +%s%N)
docker run -d --name startup-test \
  --cpus="2.0" \
  --memory="512m" \
  --memory-swap="512m" \
  -p $port:$port \
  $image

# ヘルスチェック待機
while ! curl -s -f http://localhost:$port/health > /dev/null 2>&1; do
  sleep 0.05
done

end=$(date +%s%N)
elapsed=$(( (end - start) / 1000000 ))  # ミリ秒に変換
```

### 5. その他のファイル

**ファイル**: `.gitignore`
```
# sbt
target/
project/target/
project/project/

# IDE
.idea/
.vscode/
*.iml
.bsp/

# Logs
logs/
*.log

# OS
.DS_Store
Thumbs.db
```

**ファイル**: `README.md`

以下の内容を含むREADMEを作成:
- プロジェクトの概要
- 測定対象
- 必要な環境
- 使い方（初回実行、再測定、個別ビルド）
- 測定方法の説明
- 測定結果の見方
- 期待される結果（Native Imageが最速など）
- トラブルシューティング
- カスタマイズ方法

## 実装手順

1. **プロジェクト構造の作成**
   ```bash
   mkdir -p startup-benchmark/{play-server,pekko-http-server,pekko-native-server}
   cd startup-benchmark
   ```

2. **各サーバーの実装**
   - Play Framework
   - Pekko HTTP (JVM)
   - Pekko HTTP (Native)

3. **Dockerfileの作成**
   - 各サーバー用のDockerfile

4. **測定スクリプトの実装**
   - `measure.sh` の作成
   - 実行権限の付与: `chmod +x measure.sh`

5. **ドキュメントの作成**
   - README.md
   - .gitignore

## 検証方法

実装後、以下の手順で動作確認してください：

1. **ビルドテスト**
   ```bash
   ./measure.sh --build
   ```

2. **個別起動テスト**
   ```bash
   # Play Framework
   docker run -p 9000:9000 play-server:latest
   curl http://localhost:9000/health
   
   # Pekko HTTP
   docker run -p 8080:8080 pekko-server:latest
   curl http://localhost:8080/health
   
   # Pekko Native
   docker run -p 8081:8080 pekko-native:latest
   curl http://localhost:8081/health
   ```

3. **測定実行**
   ```bash
   ./measure.sh
   ```

## 成功基準

- すべてのサーバーが正常に起動する
- `/health` エンドポイントが正しいJSONを返す
- 測定スクリプトがエラーなく完了する
- 統計情報が正しく計算される
- Native Imageの起動時間がJVMより大幅に短い（10倍以上の差）

## 注意事項

1. **Native Imageのビルド時間**
   - 初回ビルドは10-15分かかります
   - 十分なディスク容量（5GB以上）が必要

2. **ポートの競合**
   - 測定中は対象ポート（9000, 8080, 8081）を使用しないでください

3. **リソース要件**
   - Docker Desktop: メモリ4GB以上、CPU 2コア以上を推奨

4. **GraalVM Native Imageの制約**
   - リフレクションを使用する場合は設定ファイルが必要な場合があります
   - すべてのPekkoの機能が動作するとは限りません

## 期待される出力例

```
=== Scala HTTP Server Startup Benchmark ===

Measuring: Play Framework
Runs: 10, Port: 9000
Docker image: play-server:latest

  Run 1: 2534ms
  Run 2: 2612ms
  ...
  Run 10: 2489ms

Results for Play Framework:
  Min:       2341 ms
  Max:       3012 ms
  Avg:       2567 ms
  Median:    2534 ms
  StdDev:     189.3 ms

---

Measuring: Pekko HTTP (JVM)
...

Measuring: Pekko HTTP (Native)
...

=== Benchmark Complete ===
```

## 納品物

以下のファイルすべてを含むプロジェクト:

- すべてのソースコード
- すべてのビルド設定ファイル
- すべてのDockerfile
- 測定スクリプト (`measure.sh`)
- README.md
- .gitignore

すべてのファイルが正しく配置され、`./measure.sh --build` で一発で測定できる状態にしてください。

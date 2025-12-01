# Scala HTTP Server Startup Benchmark

ScalaのHTTPサーバーライブラリの起動時間を測定・比較するベンチマークシステムです。

## 📊 ベンチマーク結果

### 起動時間比較

```
                        0ms     1000ms    2000ms    3000ms    4000ms    5000ms
                        │         │         │         │         │         │
Pekko HTTP (Native)     ██ 398ms
Pekko HTTP (JVM)        █████████████████████ 2,141ms
Play Framework          █████████████████████████████████████████ 4,143ms
```

### サマリー

| フレームワーク | 平均起動時間 | JVM比 | Native比 |
|----------------|-------------|-------|----------|
| 🚀 **Pekko HTTP (Native)** | **398 ms** | 5.4x 速い | - |
| ⚡ Pekko HTTP (JVM) | 2,141 ms | - | 5.4x 遅い |
| 🎭 Play Framework | 4,143 ms | 1.9x 遅い | 10.4x 遅い |

> **💡 結論**: GraalVM Native Image により、Pekko HTTP は JVM 版の **5倍以上高速** に起動します。
> サーバーレスやコンテナ環境でのコールドスタートに最適です。

📄 詳細な結果は [docs/BENCHMARK_RESULTS.md](docs/BENCHMARK_RESULTS.md) を参照してください。

---

## 測定対象

| フレームワーク | 実行環境 | ポート |
|----------------|----------|--------|
| Play Framework 3.0.x | JVM (Temurin 17) | 9000 |
| Pekko HTTP 1.3.0 | JVM (Temurin 17) | 8080 |
| Pekko HTTP 1.3.0 | GraalVM Native Image | 8081 |

## 必要な環境

- Docker Desktop（メモリ4GB以上、CPU 2コア以上推奨）
- Bash
- curl

## 使い方

### 初回実行（ビルド + 測定）

```bash
./measure.sh --build
```

初回はsbtのビルドとDockerイメージの作成が行われます。
Native Imageのビルドには10-15分程度かかります。

### 再測定のみ

```bash
./measure.sh
```

ビルド済みのDockerイメージを使用して測定のみ実行します。

### 測定回数の指定

```bash
./measure.sh -n 20        # 20回測定
./measure.sh --build -n 5 # ビルド後に5回測定
```

### 個別のビルドと動作確認

```bash
# Play Framework
cd play-server
sbt dist
docker build -t play-server:latest .
docker run -p 9000:9000 play-server:latest
curl http://localhost:9000/health

# Pekko HTTP (JVM)
cd pekko-http-server
sbt assembly
docker build -t pekko-server:latest .
docker run -p 8080:8080 pekko-server:latest
curl http://localhost:8080/health

# Pekko HTTP (Native)
cd pekko-native-server
docker build -t pekko-native:latest .
docker run -p 8081:8080 pekko-native:latest
curl http://localhost:8081/health
```

## 測定方法

1. Dockerコンテナを起動（リソース制限: CPU 2コア、メモリ 512MB）
2. `/health` エンドポイントが応答するまでの時間を測定
3. 各フレームワークで指定回数（デフォルト10回）繰り返し
4. 統計情報（Min, Max, Avg, Median, StdDev）を計算

## 測定結果の見方

```
Results for Play Framework:
  Min:       2341 ms    ← 最も速い起動時間
  Max:       3012 ms    ← 最も遅い起動時間
  Avg:       2567 ms    ← 平均起動時間
  Median:    2534 ms    ← 中央値
  StdDev:     189.3 ms  ← 標準偏差（ばらつき）
```

## 期待される結果

実測値に基づく起動時間の目安：

1. **Pekko HTTP (Native Image)**: 366-427ms（平均398ms）
   - GraalVMのAOTコンパイルにより最速
   - コールドスタートに最適
   - 標準偏差が小さく安定

2. **Pekko HTTP (JVM)**: 2,000-2,400ms（平均2,141ms）
   - 軽量なフレームワーク
   - JVMの起動オーバーヘッドあり

3. **Play Framework**: 3,980-4,380ms（平均4,143ms）
   - フルスタックフレームワーク
   - 多くの機能を持つ分、初期化に時間がかかる

## トラブルシューティング

### ポートが使用中の場合

```bash
# 使用中のコンテナを確認
docker ps

# 停止・削除
docker stop startup-test && docker rm startup-test
```

### Dockerイメージの再ビルド

```bash
./measure.sh --build
```

### Native Imageのビルドが失敗する場合

- Dockerに十分なメモリ（4GB以上）を割り当てる
- ディスク空き容量（5GB以上）を確保する

### タイムアウトする場合

- Dockerのリソース設定を増やす
- 他のコンテナを停止する

## カスタマイズ

### 測定回数の変更

```bash
./measure.sh -n 20  # 20回測定
```

### リソース制限の変更

`measure.sh` 内の以下の行を編集：

```bash
--cpus="2.0" \
--memory="512m" \
```

### タイムアウト時間の変更

`measure.sh` 内の `TIMEOUT_SECONDS` を変更：

```bash
TIMEOUT_SECONDS=60  # 60秒に変更
```

## ライセンス

MIT


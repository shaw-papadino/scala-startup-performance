# Scala HTTP Server Startup Benchmark Results

## 測定概要

| 項目 | 値 |
|------|-----|
| 測定日 | 2024年11月30日 |
| 測定回数 | 10回 |
| リソース制限 | CPU 2コア、メモリ 512MB |
| 測定環境 | Docker Desktop on macOS |

## 測定結果サマリー

| フレームワーク | 平均起動時間 | 中央値 | 最速 | 最遅 | 標準偏差 |
|----------------|-------------|--------|------|------|---------|
| Pekko HTTP (Native) | **398 ms** | 405 ms | 366 ms | 427 ms | 6.5 ms |
| Pekko HTTP (JVM) | 2,141 ms | 2,121 ms | 2,001 ms | 2,415 ms | 34.8 ms |
| Play Framework | 4,143 ms | 4,141 ms | 3,980 ms | 4,380 ms | 46.3 ms |

## 視覚的比較

### 平均起動時間（ミリ秒）

```
Pekko HTTP (Native) |████                                                | 398 ms
Pekko HTTP (JVM)    |█████████████████████                               | 2,141 ms
Play Framework      |█████████████████████████████████████████           | 4,143 ms
                    └────────────────────────────────────────────────────┘
                    0        1000      2000      3000      4000      5000 ms
```

### 相対比較（Native Image = 1x）

```
Pekko HTTP (Native) |████████████████████████████████████████████████████| 1.0x (ベースライン)
Pekko HTTP (JVM)    |                                 ← 5.4x 遅い
Play Framework      |                                 ← 10.4x 遅い
```

## 詳細データ

### Play Framework

```
Runs: 10, Port: 9000
Docker image: play-server:latest

  Run  1: 4,245 ms
  Run  2: 4,009 ms
  Run  3: 4,380 ms
  Run  4: 4,358 ms
  Run  5: 4,209 ms
  Run  6: 4,177 ms
  Run  7: 3,980 ms
  Run  8: 4,105 ms
  Run  9: 3,983 ms
  Run 10: 3,985 ms

統計:
  Min:      3,980 ms
  Max:      4,380 ms
  Avg:      4,143 ms
  Median:   4,141 ms
  StdDev:    46.3 ms
```

### Pekko HTTP (JVM)

```
Runs: 10, Port: 8080
Docker image: pekko-server:latest

  Run  1: 2,081 ms
  Run  2: 2,092 ms
  Run  3: 2,038 ms
  Run  4: 2,134 ms
  Run  5: 2,415 ms
  Run  6: 2,189 ms
  Run  7: 2,001 ms
  Run  8: 2,125 ms
  Run  9: 2,117 ms
  Run 10: 2,225 ms

統計:
  Min:      2,001 ms
  Max:      2,415 ms
  Avg:      2,141 ms
  Median:   2,121 ms
  StdDev:    34.8 ms
```

### Pekko HTTP (Native Image)

```
Runs: 10, Port: 8081
Docker image: pekko-native:latest

  Run  1: 404 ms
  Run  2: 427 ms
  Run  3: 366 ms
  Run  4: 397 ms
  Run  5: 421 ms
  Run  6: 415 ms
  Run  7: 375 ms
  Run  8: 369 ms
  Run  9: 409 ms
  Run 10: 406 ms

統計:
  Min:      366 ms
  Max:      427 ms
  Avg:      398 ms
  Median:   405 ms
  StdDev:    6.5 ms
```

## 考察

### 1. Native Image の圧倒的な起動速度

Pekko HTTP (Native Image) は平均 **398ms** で起動し、JVM版の約 **5.4倍**、Play Frameworkの約 **10.4倍** 高速です。これは GraalVM の AOT (Ahead-of-Time) コンパイルにより、以下が実現されるためです：

- JVMの起動オーバーヘッドが不要
- クラスローディングが事前完了
- JITコンパイルが不要

### 2. 安定性の違い

| フレームワーク | 標準偏差 | 変動係数 (CV) |
|----------------|---------|---------------|
| Pekko HTTP (Native) | 6.5 ms | 1.6% |
| Pekko HTTP (JVM) | 34.8 ms | 1.6% |
| Play Framework | 46.3 ms | 1.1% |

Native Image は標準偏差が最も小さく、起動時間が安定しています。

### 3. フレームワークの違い

- **Play Framework**: フルスタックフレームワークとして多くの機能（ルーティング、テンプレート、セッション管理など）を初期化するため、起動に時間がかかります。
- **Pekko HTTP**: 軽量なHTTPライブラリで、必要最小限の初期化のみ行うため高速です。

## ユースケース別推奨

| ユースケース | 推奨 | 理由 |
|-------------|------|------|
| サーバーレス / Lambda | Native Image | コールドスタートが最小 |
| Kubernetes / コンテナ | Native Image | スケールアウト時に即座に応答可能 |
| 長時間稼働サーバー | JVM | JITによる最適化でスループットが向上 |
| 開発・プロトタイプ | Play Framework | 豊富な機能と高い生産性 |

## 測定環境詳細

### ハードウェア

- macOS (Apple Silicon / Intel)
- Docker Desktop 4.x

### ソフトウェアバージョン

| コンポーネント | バージョン |
|---------------|-----------|
| Scala | 3.3.3 |
| Play Framework | 3.0.x |
| Pekko HTTP | 1.1.x |
| GraalVM Native Image | 22.x |
| JVM (Temurin) | 17 |

### Docker リソース制限

```bash
--cpus="2.0"
--memory="512m"
--memory-swap="512m"
```

## 再現方法

```bash
# リポジトリをクローン
git clone <repository-url>
cd scala-startup-performance

# ビルドと測定（初回は10-15分かかります）
./measure.sh --build

# 測定のみ（ビルド済みの場合）
./measure.sh

# 回数を指定して測定
./measure.sh -n 20
```


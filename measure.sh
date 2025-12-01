#!/bin/bash

set -e

# カラー定義
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 設定
DEFAULT_RUNS=10
TIMEOUT_SECONDS=30
SLEEP_BETWEEN_RUNS=1

# 引数解析
BUILD=false
RUNS=$DEFAULT_RUNS

while [[ $# -gt 0 ]]; do
    case $1 in
        --build)
            BUILD=true
            shift
            ;;
        -n)
            RUNS="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 [--build] [-n RUNS]"
            echo ""
            echo "Options:"
            echo "  --build    Build all projects before measuring"
            echo "  -n RUNS    Number of measurement runs (default: $DEFAULT_RUNS)"
            echo "  -h, --help Show this help message"
            exit 0
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            exit 1
            ;;
    esac
done

# スクリプトのディレクトリに移動
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo -e "${BLUE}=== Scala HTTP Server Startup Benchmark ===${NC}"
echo ""

# ビルド関数
build_play() {
    echo -e "${YELLOW}Building Play Framework server...${NC}"
    cd "$SCRIPT_DIR/play-server"
    sbt dist
    docker build -t play-server:latest .
    echo -e "${GREEN}Play Framework server built successfully${NC}"
    cd "$SCRIPT_DIR"
}

build_pekko_jvm() {
    echo -e "${YELLOW}Building Pekko HTTP (JVM) server...${NC}"
    cd "$SCRIPT_DIR/pekko-http-server"
    sbt assembly
    docker build -t pekko-server:latest .
    echo -e "${GREEN}Pekko HTTP (JVM) server built successfully${NC}"
    cd "$SCRIPT_DIR"
}

build_pekko_native() {
    echo -e "${YELLOW}Building Pekko HTTP (Native) server...${NC}"
    echo -e "${YELLOW}Note: This may take 10-15 minutes...${NC}"
    cd "$SCRIPT_DIR/pekko-native-server"
    docker build -t pekko-native:latest .
    echo -e "${GREEN}Pekko HTTP (Native) server built successfully${NC}"
    cd "$SCRIPT_DIR"
}

# ビルド実行
if [ "$BUILD" = true ]; then
    echo -e "${BLUE}Building all projects...${NC}"
    echo ""
    build_play
    echo ""
    build_pekko_jvm
    echo ""
    build_pekko_native
    echo ""
    echo -e "${GREEN}All builds completed successfully${NC}"
    echo ""
fi

# 統計計算関数
calc_min() {
    echo "$@" | tr ' ' '\n' | sort -n | head -1
}

calc_max() {
    echo "$@" | tr ' ' '\n' | sort -n | tail -1
}

calc_avg() {
    local sum=0
    local count=0
    for val in "$@"; do
        sum=$((sum + val))
        count=$((count + 1))
    done
    echo $((sum / count))
}

calc_median() {
    local sorted=($(echo "$@" | tr ' ' '\n' | sort -n))
    local count=${#sorted[@]}
    local mid=$((count / 2))
    if [ $((count % 2)) -eq 0 ]; then
        echo $(( (sorted[mid-1] + sorted[mid]) / 2 ))
    else
        echo ${sorted[mid]}
    fi
}

calc_stddev() {
    local avg=$(calc_avg "$@")
    local sum_sq=0
    local count=0
    for val in "$@"; do
        local diff=$((val - avg))
        sum_sq=$((sum_sq + diff * diff))
        count=$((count + 1))
    done
    # 整数演算で標準偏差を計算（小数点以下1桁）
    local variance=$((sum_sq * 10 / count))
    # 平方根の近似計算
    local result=0
    local x=$variance
    while [ $x -gt 0 ]; do
        result=$((result + 1))
        x=$((x - result * 2 - 1))
        if [ $x -lt 0 ]; then
            break
        fi
    done
    # 10で割って小数点表示
    local int_part=$((result / 10))
    local dec_part=$((result % 10))
    echo "${int_part}.${dec_part}"
}

# クリーンアップ関数
cleanup() {
    docker stop startup-test > /dev/null 2>&1 || true
    docker rm startup-test > /dev/null 2>&1 || true
}

# 測定関数
measure_server() {
    local name="$1"
    local image="$2"
    local port="$3"
    local container_port="$4"
    
    echo -e "${BLUE}Measuring: $name${NC}"
    echo "Runs: $RUNS, Port: $port"
    echo "Docker image: $image"
    echo ""
    
    local results=()
    
    for i in $(seq 1 $RUNS); do
        # クリーンアップ
        cleanup
        
        # 開始時間を記録
        local start=$(date +%s%N)
        
        # コンテナ起動
        docker run -d --name startup-test \
            --cpus="2.0" \
            --memory="512m" \
            --memory-swap="512m" \
            -p "$port:$container_port" \
            "$image" > /dev/null 2>&1
        
        # ヘルスチェック待機（タイムアウト付き）
        local elapsed=0
        local timeout_ns=$((TIMEOUT_SECONDS * 1000000000))
        
        while ! curl -s -f "http://localhost:$port/health" > /dev/null 2>&1; do
            sleep 0.05
            local now=$(date +%s%N)
            elapsed=$((now - start))
            if [ $elapsed -gt $timeout_ns ]; then
                echo -e "${RED}  Run $i: TIMEOUT (>${TIMEOUT_SECONDS}s)${NC}"
                cleanup
                continue 2
            fi
        done
        
        # 終了時間を記録
        local end=$(date +%s%N)
        local elapsed_ms=$(( (end - start) / 1000000 ))
        
        echo -e "  Run $i: ${GREEN}${elapsed_ms}ms${NC}"
        results+=($elapsed_ms)
        
        # クリーンアップ
        cleanup
        
        # 次の測定まで待機
        sleep $SLEEP_BETWEEN_RUNS
    done
    
    echo ""
    
    # 統計を計算・表示
    if [ ${#results[@]} -gt 0 ]; then
        local min=$(calc_min "${results[@]}")
        local max=$(calc_max "${results[@]}")
        local avg=$(calc_avg "${results[@]}")
        local median=$(calc_median "${results[@]}")
        local stddev=$(calc_stddev "${results[@]}")
        
        echo -e "${BLUE}Results for $name:${NC}"
        printf "  Min:       %6d ms\n" $min
        printf "  Max:       %6d ms\n" $max
        printf "  Avg:       %6d ms\n" $avg
        printf "  Median:    %6d ms\n" $median
        printf "  StdDev:    %6s ms\n" $stddev
    else
        echo -e "${RED}No successful measurements for $name${NC}"
    fi
    
    echo ""
}

# トラップ設定
trap cleanup EXIT

# Dockerイメージの存在確認
check_image() {
    local image="$1"
    if ! docker image inspect "$image" > /dev/null 2>&1; then
        echo -e "${RED}Error: Docker image '$image' not found.${NC}"
        echo -e "${YELLOW}Please run with --build option first: $0 --build${NC}"
        exit 1
    fi
}

# 測定実行
echo -e "${BLUE}Starting measurements...${NC}"
echo ""

# Play Framework
check_image "play-server:latest"
measure_server "Play Framework" "play-server:latest" 9000 9000
echo "---"
echo ""

# Pekko HTTP (JVM)
check_image "pekko-server:latest"
measure_server "Pekko HTTP (JVM)" "pekko-server:latest" 8080 8080
echo "---"
echo ""

# Pekko HTTP (Native)
check_image "pekko-native:latest"
measure_server "Pekko HTTP (Native)" "pekko-native:latest" 8081 8080

echo -e "${BLUE}=== Benchmark Complete ===${NC}"


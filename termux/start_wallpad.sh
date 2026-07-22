#!/data/data/com.termux/files/usr/bin/bash
# 월패드 연동 엔진 실행 (wake-lock 획득 + 비정상 종료 시 자동 재시작)
ENGINE_DIR="$HOME/ha_addons/sds_wallpad"
LOG="$HOME/wallpad_run.log"

# 화면이 꺼져도 CPU가 잠들지 않도록 wake-lock 획득
termux-wake-lock 2>/dev/null || true

cd "$ENGINE_DIR" || { echo "엔진 디렉토리 없음: $ENGINE_DIR (setup.sh 먼저 실행)"; exit 1; }

while true; do
    echo "[$(date '+%F %T')] sds_wallpad 시작" >> "$LOG"
    ./run_standalone.sh >> "$LOG" 2>&1
    echo "[$(date '+%F %T')] 종료됨 — 10초 후 재시작" >> "$LOG"
    sleep 10
done

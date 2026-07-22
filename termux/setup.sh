#!/data/data/com.termux/files/usr/bin/bash
# 갤럭시 S7 Edge (Termux) 월패드 서버 설치 스크립트
# 사용법: Termux에서  bash setup.sh
set -e

REPO_URL="https://github.com/nsy1217/wallpad.git"
ENGINE_URL="https://github.com/n-andflash/ha_addons.git"

echo "==> [1/5] Termux 패키지 설치"
pkg update -y && pkg upgrade -y
pkg install -y git python nodejs ndk-sysroot clang make termux-api

echo "==> [2/5] 월패드 연동 엔진(sds_wallpad) 다운로드"
if [ ! -d "$HOME/ha_addons" ]; then
    git clone "$ENGINE_URL" "$HOME/ha_addons"
else
    git -C "$HOME/ha_addons" pull --ff-only || true
fi

echo "==> [3/5] 이 저장소(설정/스크립트) 다운로드"
if [ ! -d "$HOME/wallpad" ]; then
    git clone "$REPO_URL" "$HOME/wallpad"
else
    git -C "$HOME/wallpad" pull --ff-only || true
fi

echo "==> [4/5] 1차 실행으로 options_standalone.json 생성"
cd "$HOME/ha_addons/sds_wallpad"
chmod +x run_standalone.sh
# 설정 파일이 없으면 1차 실행에서 자동 생성됨 (생성 후 바로 종료되어도 정상)
if [ ! -f options_standalone.json ]; then
    ./run_standalone.sh || true
fi
# 그래도 없으면 이 저장소의 템플릿 복사
if [ ! -f options_standalone.json ]; then
    cp "$HOME/wallpad/termux/options_standalone.json" options_standalone.json
fi

echo "==> [5/5] Termux:Boot 자동시작 스크립트 배치"
mkdir -p "$HOME/.termux/boot"
cp "$HOME/wallpad/termux/boot/start-wallpad.sh" "$HOME/.termux/boot/start-wallpad.sh"
chmod +x "$HOME/.termux/boot/start-wallpad.sh" "$HOME/wallpad/termux/start_wallpad.sh"

echo ""
echo "설치 완료. 다음 순서로 진행하세요:"
echo "  1) nano ~/ha_addons/sds_wallpad/options_standalone.json"
echo "     - serial.port  : /dev/ttyUSB0 (인식 안 되면 /dev/ttyACM0)"
echo "     - mqtt.server  : Home Assistant IP"
echo "     - mqtt.user / passwd : Mosquitto 계정"
echo "  2) bash ~/wallpad/termux/start_wallpad.sh   # 수동 실행 테스트"
echo "  3) Termux:Boot 앱 설치 후 재부팅 1회        # 자동시작 활성화"

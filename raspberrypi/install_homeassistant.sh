#!/bin/bash
# =============================================================================
# (선택) Home Assistant Container 설치 스크립트 — 라즈베리파이 3B+ 겸용 운영
#
# 별도의 Home Assistant 서버가 이미 있다면 이 스크립트는 필요 없습니다.
# HA가 아직 없어서 라즈베리파이 3B+ 한 대로 [월패드 중계 + HA]를 모두 돌리려는
# 경우에만 실행하세요. (RAM 1GB라 동작은 하지만 첫 부팅/업데이트가 느립니다.)
#
# 사용법: bash wallpad/raspberrypi/install_homeassistant.sh
# 설치 후: 브라우저에서 http://<라즈베리파이IP>:8123 접속 → 초기 계정 생성
# =============================================================================
set -euo pipefail

if [ "$(id -u)" -eq 0 ]; then
    echo "오류: root가 아닌 일반 계정(pi)으로 실행하세요."
    exit 1
fi

echo "==> [1/3] Docker 설치"
if ! command -v docker >/dev/null 2>&1; then
    curl -fsSL https://get.docker.com | sudo sh
fi
sudo usermod -aG docker "$USER"

echo "==> [2/3] Home Assistant Container 실행 (부팅 자동시작)"
sudo mkdir -p /opt/homeassistant/config
sudo docker rm -f homeassistant 2>/dev/null || true
sudo docker run -d \
    --name homeassistant \
    --restart unless-stopped \
    --network host \
    -e TZ=Asia/Seoul \
    -v /opt/homeassistant/config:/config \
    ghcr.io/home-assistant/home-assistant:stable

echo "==> [3/3] 완료 대기 (최초 실행은 수 분 걸릴 수 있습니다)"
IP="$(hostname -I | awk '{print $1}')"
echo
echo "============================================================"
echo " Home Assistant 설치 완료!"
echo " 접속 주소: http://${IP}:8123  (첫 화면까지 5~10분 소요 가능)"
echo
echo " 이후 순서:"
echo "  1. 초기 계정 생성"
echo "  2. 설정 → 기기 및 서비스 → 통합구성요소 추가 → MQTT"
echo "     브로커: 127.0.0.1 / 포트: 1883 / 계정: wallpad + 설정한 비밀번호"
echo "  3. 스마트폰에 Home Assistant Companion 앱 설치 후 http://${IP}:8123 연결"
echo "============================================================"

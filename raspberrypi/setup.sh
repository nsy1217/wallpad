#!/bin/bash
# =============================================================================
# 삼성 EZON 월패드(SHN-3021XM) ↔ Home Assistant 연동
# 라즈베리파이 3B+ RS485-MQTT 중계 서버 원커맨드 설치 스크립트
#
# 대상 OS : Raspberry Pi OS Lite (64-bit)
# 사용법  : pi 계정으로 SSH 접속 후
#             git clone https://github.com/nsy1217/wallpad.git
#             bash wallpad/raspberrypi/setup.sh
#           (비밀번호를 미리 지정하려면: MQTT_PASS=비밀번호 bash wallpad/raspberrypi/setup.sh)
#
# 하는 일 :
#   1) 필수 패키지 설치 (python3, pyserial, paho-mqtt, mosquitto, git)
#   2) 시리얼 포트 접근 권한 부여 (dialout 그룹)
#   3) Mosquitto MQTT 브로커 설정 (계정 인증, 부팅 자동시작)
#   4) 월패드 연동 엔진 sds_wallpad 다운로드 (n-andflash/ha_addons)
#   5) options_standalone.json 설정 파일 배치 (MQTT 계정 자동 주입)
#   6) systemd 서비스 등록 → 부팅 자동시작 + 크래시 시 5초 후 자동 재시작
# =============================================================================
set -euo pipefail

MQTT_USER="${MQTT_USER:-wallpad}"
ENGINE_URL="https://github.com/n-andflash/ha_addons.git"
ENGINE_DIR="$HOME/ha_addons"
APP_DIR="$ENGINE_DIR/sds_wallpad"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [ "$(id -u)" -eq 0 ]; then
    echo "오류: root가 아닌 일반 계정(pi)으로 실행하세요. (sudo 없이 bash setup.sh)"
    exit 1
fi

echo "==> [1/6] 패키지 설치"
sudo apt-get update
sudo apt-get install -y git python3 python3-serial python3-paho-mqtt \
                        mosquitto mosquitto-clients

echo "==> [2/6] 시리얼 포트 접근 권한 (dialout 그룹 추가)"
sudo usermod -aG dialout "$USER"

echo "==> [3/6] Mosquitto MQTT 브로커 설정"
if [ -z "${MQTT_PASS:-}" ]; then
    read -rsp "MQTT 비밀번호 설정 (HA 연동 시 사용, 계정: ${MQTT_USER}): " MQTT_PASS
    echo
fi
sudo touch /etc/mosquitto/passwd
sudo mosquitto_passwd -b /etc/mosquitto/passwd "$MQTT_USER" "$MQTT_PASS"
sudo tee /etc/mosquitto/conf.d/wallpad.conf > /dev/null <<'EOF'
# 삼성 월패드 연동용 — LAN 내 접속 허용 + 계정 인증
listener 1883
allow_anonymous false
password_file /etc/mosquitto/passwd
EOF
sudo systemctl enable mosquitto
sudo systemctl restart mosquitto

echo "==> [4/6] 월패드 연동 엔진(sds_wallpad) 다운로드"
if [ ! -d "$ENGINE_DIR" ]; then
    git clone "$ENGINE_URL" "$ENGINE_DIR"
else
    git -C "$ENGINE_DIR" pull --ff-only || true
fi

echo "==> [5/6] 설정 파일(options_standalone.json) 배치"
mkdir -p "$APP_DIR/log"
if [ ! -f "$APP_DIR/options_standalone.json" ]; then
    cp "$REPO_DIR/raspberrypi/options_standalone.json" "$APP_DIR/options_standalone.json"
fi
# MQTT 계정 정보를 설정 파일에 주입 (이미 있으면 계정 정보만 갱신)
python3 - "$APP_DIR/options_standalone.json" "$MQTT_USER" "$MQTT_PASS" <<'PYEOF'
import json, sys
path, user, passwd = sys.argv[1], sys.argv[2], sys.argv[3]
with open(path) as f:
    opt = json.load(f)
opt["mqtt"]["server"] = "127.0.0.1"
opt["mqtt"]["need_login"] = True
opt["mqtt"]["user"] = user
opt["mqtt"]["passwd"] = passwd
with open(path, "w") as f:
    json.dump(opt, f, indent="\t", ensure_ascii=False)
print("    mqtt 계정 주입 완료:", path)
PYEOF

echo "==> [6/6] systemd 서비스 등록 (부팅 자동시작 + 자동 재시작)"
sed -e "s|__USER__|$USER|g" -e "s|__APP_DIR__|$APP_DIR|g" \
    "$REPO_DIR/raspberrypi/sds_wallpad.service" \
    | sudo tee /etc/systemd/system/sds_wallpad.service > /dev/null
sudo systemctl daemon-reload
sudo systemctl enable sds_wallpad
sudo systemctl restart sds_wallpad

sleep 3
echo
echo "--- 서비스 상태 ---"
sudo systemctl --no-pager -l status sds_wallpad || true

IP="$(hostname -I | awk '{print $1}')"
echo
echo "============================================================"
echo " 설치 완료!"
echo "============================================================"
echo " 라즈베리파이 IP        : ${IP}"
echo " MQTT 브로커            : ${IP}:1883  (계정: ${MQTT_USER})"
echo
echo " [다음 단계]"
echo " 1. RS485 컨버터 연결 확인:  ls /dev/ttyUSB*"
echo "    - 결선/신호 진단:        bash wallpad/raspberrypi/check_rs485.sh"
echo " 2. 실시간 로그 확인:        journalctl -u sds_wallpad -f"
echo "    - 월패드 패킷 파싱 로그가 흐르면 정상입니다."
echo " 3. Home Assistant 에서:"
echo "    설정 → 기기 및 서비스 → 통합구성요소 추가 → MQTT"
echo "    브로커 ${IP}, 포트 1883, 계정 ${MQTT_USER}/설정한 비밀번호 입력"
echo "    → sds_wallpad 기기(조명/난방/엘리베이터/공동현관 등) 자동 등록"
echo " 4. 푸시 알림 자동화:        homeassistant/automations_example.yaml 참고"
echo
echo " ※ dialout 그룹 권한은 재로그인 후 적용됩니다."
echo "   Permission denied 발생 시 로그아웃 후 다시 SSH 접속하거나 재부팅하세요."
echo "============================================================"

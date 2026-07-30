#!/bin/bash
# RS485 결선/신호 진단 스크립트
# 사용법: bash check_rs485.sh [포트] [초]   (기본: /dev/ttyUSB0, 5초)
#
# 정상이면 월패드가 주기적으로 뿌리는 패킷(a1 5a, ac.., ae.., b0.. 등)이
# 계속 흘러나옵니다. 아무것도 안 나오면 A+/B- 결선 반대 또는 컨버터 딥스위치를
# 확인하세요. (A/B를 반대로 꽂아도 기기가 파손되지는 않습니다.)
set -u

PORT="${1:-/dev/ttyUSB0}"
DUR="${2:-5}"

if [ ! -e "$PORT" ]; then
    echo "오류: $PORT 가 없습니다."
    echo "  - USB to RS485 컨버터가 라즈베리파이 USB 포트에 꽂혀 있는지 확인"
    echo "  - 다른 이름으로 잡혔는지 확인:  ls /dev/ttyUSB* /dev/ttyACM*"
    exit 1
fi

# sds_wallpad 서비스가 포트를 잡고 있으면 진단 동안 잠시 중지
RESTART=0
if systemctl is-active --quiet sds_wallpad 2>/dev/null; then
    echo "sds_wallpad 서비스가 포트 사용 중 → 진단 동안 잠시 중지합니다."
    sudo systemctl stop sds_wallpad
    RESTART=1
fi

# 삼성 SDS 월패드: 9600bps, 8 데이터비트, Even 패리티, 1 스톱비트 (8E1)
stty -F "$PORT" 9600 cs8 parenb -parodd -cstopb raw -echo

echo "${DUR}초간 ${PORT} 수신 데이터를 덤프합니다..."
timeout "$DUR" cat "$PORT" | od -A x -t x1z -v
echo
echo "덤프 종료. 데이터가 전혀 없었다면:"
echo "  1) 컨버터의 A+ / B- 선을 서로 바꿔 연결"
echo "  2) 컨버터 딥스위치가 [RS485] 위치인지 확인"
echo "  3) 게이트웨이 485_2 포트에 RJ45가 딸깍 소리 나게 꽂혔는지 확인"

if [ "$RESTART" = 1 ]; then
    echo "sds_wallpad 서비스를 다시 시작합니다."
    sudo systemctl start sds_wallpad
fi

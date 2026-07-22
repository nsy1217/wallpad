# 문제 해결 가이드

## 1. 시리얼 포트 접근 (`/dev/ttyUSB0` 이 없거나 Permission denied)

안드로이드에서 가장 흔히 막히는 지점입니다. 상황별로 순서대로 시도하세요.

### 1-1. 장치 인식 확인
```sh
ls /dev/ttyUSB* /dev/ttyACM* 2>/dev/null
```
- `/dev/ttyACM0` 으로 잡히는 컨버터(CH340 아닌 CDC 계열)가 있으므로,
  보이면 `options_standalone.json`의 `serial.port`를 그 경로로 수정합니다.
- 아무것도 안 보이면: OTG 젠더 ↔ 허브 ↔ 컨버터 연결 순서와 허브 외부 전원(5V)
  연결 여부를 확인하고, 다른 USB 포트에 컨버터를 꽂아봅니다.

### 1-2. 비루팅 기기에서 Permission denied 가 나는 경우
비루팅 안드로이드는 일반 앱(Termux)이 `/dev/ttyUSB0`을 직접 열 수 없는 경우가
많습니다. 선택지는 세 가지입니다.

1. **루팅된 기기라면**: `su` 후 `chmod 666 /dev/ttyUSB0` (부팅 시마다 필요 —
   Magisk 부팅 스크립트로 등록).
2. **termux-usb 프록시 (비루팅)**: Termux:API의 `termux-usb`로 안드로이드 USB
   권한 팝업을 통해 장치 파일 디스크립터를 얻는 방식입니다.
   ```sh
   pkg install termux-api
   termux-usb -l                  # 장치 목록 확인
   termux-usb -r /dev/bus/usb/001/002   # 권한 요청 (팝업 승인)
   ```
   이후 pyserial이 직접 열 수 없으므로, usb 시리얼 브리지(예: `termux-usb -e`로
   fd를 넘겨받는 소켓 브리지)를 거쳐 socket 모드로 연결해야 합니다.
3. **가장 간단한 우회 — EW11 (RS485-WiFi) 사용**: USB 시리얼을 아예 쓰지 않고
   EW11을 월패드 신호선에 직결한 뒤 `serial_mode: "socket"` + EW11 IP/포트(8899)로
   설정합니다. 단, 타이밍 제어가 필요한 일부 기능(엘리베이터 호출 등)은 제한될 수
   있습니다.

## 2. MQTT 연결 실패

- Termux에서 브로커 연결 확인:
  ```sh
  ping -c 3 <HA_IP>
  ```
- Mosquitto 애드온 로그에서 로그인 실패 여부 확인 (계정/비밀번호 오타).
- `mqtt.need_login`이 `true`인지, HA의 MQTT 통합에 같은 브로커가 잡혀 있는지 확인.
- 포트 1883이 맞는지 (TLS 사용 시 8883).

## 3. 기기가 HA에 자동 등록되지 않음

- MQTT 통합 옵션에서 **"새로 추가된 구성요소를 활성화"(discovery)** 가 켜져 있는지 확인.
- `options_standalone.json`의 `mqtt.discovery: true` 확인.
- 엔진 로그(`sds_wallpad.log`)에 월패드 패킷 파싱 내용이 나오는지 확인 —
  패킷이 전혀 없으면 결선(A+/B− 반대 연결 포함)을 의심.

## 4. 패킷이 수신되지 않거나 깨짐

- A+/B−를 서로 바꿔 연결해봅니다 (반대로 물려도 파손되지는 않음).
- GND 연결 여부 확인 (3선 결선 필수).
- `rs485.dump_time`을 30 정도로 설정 후 재실행하면 원시 패킷 덤프가 로그에 출력됩니다.
  체크섬 오류가 계속되면 baudrate(9600)와 parity(E) 확인.
- 명령은 전송되는데 간헐적으로 무시되면 `rs485.early_response` 값을 0~3 사이에서
  조정합니다.

## 5. 서버가 자꾸 죽거나 밤에 멈춤

- `termux-wake-lock`이 걸려 있는지 확인 (`start_wallpad.sh`가 자동 획득).
- 안드로이드 설정 → 배터리 → Termux 앱을 **절전 예외(최적화 제외)** 로 등록.
- Termux:Boot가 설치되어 있고 설치 후 재부팅을 1회 했는지 확인.
- 로그 확인: `tail -f ~/wallpad_run.log`

## 6. 12V VCC 관련 (중요)

계측 시 12~15V 고정 전압이 나오는 선은 월패드 전원선입니다. 컨버터/허브에 연결하는
순간 기기가 파손됩니다. 절연테이프로 마감하고 어떤 단자에도 연결하지 마세요.

## 추가 지원

- 업스트림 이슈: https://github.com/n-andflash/ha_addons/issues
  (로그 파일 `sds_wallpad.log`와 설정 내용(비밀번호 제외) 첨부)
- 한국 HA 커뮤니티: https://cafe.naver.com/koreassistant

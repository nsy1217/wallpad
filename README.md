# 삼성 EZON 월패드 → Home Assistant 연동 (라즈베리파이 3B+)

통신단자함의 삼성 SDS/EZON **SHN-3021XM** 홈게이트웨이 485_2 포트에
**라즈베리파이 3B+ + USB to RS485 컨버터**를 직결하여, 24시간 동작하는
RS485-MQTT 중계 서버를 구축하고 스마트폰 Home Assistant 앱으로
조명·난방·엘리베이터·공동현관 문열기·초인종 알림을 사용하는 프로젝트입니다.

- 기준 문서: `docs/Samsung_Wallpad_HomeAssistant_PRD.pdf` (v1.0)
- 연동 엔진: [n-andflash/ha_addons — sds_wallpad](https://github.com/n-andflash/ha_addons) (standalone 모드)
- 이전 방식(갤럭시 S7 Edge + Termux)은 [`termux/README.md`](termux/README.md) 참고 (레거시)

> **PRD와 달라진 점**: PRD에는 중계 서버가 Node.js + PM2로 되어 있으나, 실제
> `sds_wallpad` 엔진은 **Python**(pyserial + paho-mqtt)입니다. 따라서 PRD의
> `npm install` / PM2 절차 대신, 같은 목적(부팅 자동시작 + 크래시 자동 재시작)을
> 라즈베리파이 표준 방식인 **systemd 서비스**로 구성했습니다. Node.js 설치가
> 아예 필요 없어 더 가볍고 안정적입니다.

## 전체 구조

```
[단자함: EZON SHN-3021XM 게이트웨이]
   │ 485_2 포트 (RJ45, 485_1과 내부 병렬)
   │   Pin 8 갈색      ──▶ RS485 컨버터 A+
   │   Pin 7 갈색/흰색 ──▶ RS485 컨버터 B-
   ▼
[USB to RS485 컨버터 (딥스위치 RS485 위치)]
   │ USB
   ▼
[라즈베리파이 3B+ — 단자함 내 상시 동작]
   ├─ Raspberry Pi OS Lite (64-bit)
   ├─ sds_wallpad (Python, systemd 자동 구동)
   └─ Mosquitto MQTT 브로커
   │ 유선 LAN
   ▼
[공유기] ──▶ [Home Assistant] ──▶ [스마트폰 HA Companion 앱]
                                    ├─ 조명/난방/엘리베이터/문열기 대시보드
                                    └─ 공동현관/초인종 푸시 알림
```

## 자재 명세 (BOM)

| 품목 | 사양 | 비고 |
|---|---|---|
| 중계 서버 | Raspberry Pi 3B+ (RAM 1GB, 온보드 LAN) | 내장 RJ45 + USB 4포트로 허브 불필요 |
| 저장 매체 | MicroSD 16GB 이상, Class 10 | Raspberry Pi OS Lite 64-bit |
| 통신 컨버터 | Coms USB to RS485/RS232 | **딥스위치 [RS485] 위치 필수** |
| 연결 케이블 | UTP 랜선 (한쪽 RJ45, 한쪽 탈피) | 갈색(A+), 갈색/흰색(B-) 2선만 사용 |
| 전원 | 5V 2.5~3A Micro USB 어댑터 | 단자함 내 멀티탭 상시 연결 |

## 단계 1: MicroSD OS 세팅 (PC 작업)

1. [Raspberry Pi Imager](https://www.raspberrypi.com/software/) 실행
   → Device: **Raspberry Pi 3** → OS: **Raspberry Pi OS Lite (64-bit)**
2. **[Edit Settings]** (OS 맞춤 설정):
   - 사용자 이름 `pi` / 비밀번호 설정
   - Timezone: `Asia/Seoul`, Keyboard: `us`
   - **[Services] 탭: SSH 활성화 (비밀번호 인증)**
3. 쓰기/검증 완료 후 분리 → 라즈베리파이에 장착

## 단계 2: RS485 케이블 제작 및 결선

1. UTP 랜선 한쪽 겉피복을 벗기고 **갈색(Pin 8)**, **갈색/흰색(Pin 7)** 두 선만
   약 0.5cm 탈피. 나머지 6개 속선은 짧게 잘라 절연테이프로 마감.
2. 컨버터 터미널에 나사 고정:
   - 갈색 → **A+ (TXD)**
   - 갈색/흰색 → **B- (RXD)**
   - 컨버터 딥스위치가 **[RS485]** 쪽인지 확인
3. 랜선의 RJ45 잭을 게이트웨이 **485_2 포트**에 딸깍 소리 나게 삽입
   (485_1과 내부 병렬이라 기존 배선은 건드리지 않음)
4. 컨버터 USB를 라즈베리파이 USB 포트에, 유선 랜선과 전원 연결

> A+/B-를 반대로 꽂아도 파손되지는 않습니다. 신호가 안 읽히면 두 선을 서로
> 바꿔보세요.

## 단계 3: 라즈베리파이 소프트웨어 설치 (원커맨드)

공유기 관리 페이지에서 라즈베리파이 IP 확인 후 PC에서 SSH 접속:

```sh
ssh pi@192.168.0.XX
```

접속 후 아래 두 줄 실행 — 나머지는 스크립트가 전부 처리합니다:

```sh
git clone https://github.com/nsy1217/wallpad.git
bash wallpad/raspberrypi/setup.sh
```

스크립트가 하는 일:
패키지 설치 → 시리얼 권한(dialout) → **Mosquitto 브로커 설정**(계정 `wallpad`,
비밀번호는 실행 중 입력) → `sds_wallpad` 엔진 다운로드 → 설정 파일 자동 생성
→ **systemd 서비스 등록**(부팅 자동시작 + 크래시 자동 재시작).

설치 후 확인:

```sh
bash wallpad/raspberrypi/check_rs485.sh   # 결선 확인 — 패킷 덤프가 흐르면 정상
journalctl -u sds_wallpad -f              # 중계 서버 실시간 로그
```

설정 변경이 필요하면 `~/ha_addons/sds_wallpad/options_standalone.json` 수정 후
`sudo systemctl restart sds_wallpad`. 주요 항목:

| 항목 | 기본값 | 설명 |
|---|---|---|
| `serial.port` | `/dev/ttyUSB0` | 인식 안 되면 `/dev/ttyACM0` 시도 |
| `wallpad_mode` | `on` | 조명/난방/환기 등 기본 장치 연동 |
| `intercom_mode` | `on` | 공동현관/현관 초인종 감지 + 문열기 |
| `entrance_mode` | `minimal` | 엘리베이터 호출. 성공률 낮으면 [설정 가이드](https://github.com/n-andflash/ha_addons/tree/master/sds_wallpad#entrance_mode-off--minimal--full) 참고해 `full` 전환(기존 현관 스위치 분리 필요) |

## 단계 4: Home Assistant 연동

이미 사용 중인 HA가 있다면 바로 진행하세요.
**HA가 아직 없다면** 라즈베리파이 한 대로 겸용 운영이 가능합니다:
`bash wallpad/raspberrypi/install_homeassistant.sh` (Docker 기반, 선택 사항)

1. HA에서 **설정 → 기기 및 서비스 → 통합구성요소 추가 → MQTT**
   - 브로커: **라즈베리파이 IP**, 포트 1883
   - 계정: `wallpad` / setup.sh에서 설정한 비밀번호
2. 잠시 후 MQTT discovery로 기기가 자동 등록됩니다:
   조명 스위치, 난방 온도조절기, 엘리베이터 호출, 공동현관/현관 문열기,
   초인종 센서, 에너지 사용량 등
3. 스마트폰에 **Home Assistant Companion** 앱 설치 → HA 주소로 로그인
4. 푸시 알림 자동화 등록: [`homeassistant/automations_example.yaml`](homeassistant/automations_example.yaml)
   - 공동현관 호출 시 팝업 알림 + **"문열기" 버튼으로 원격 개방**
   - 세대 현관 초인종 알림
   - 주차 입차 알림은 단지별 패킷 분석이 필요합니다 (파일 내 안내 참고)

## 단계 5: 외부 접속 (선택)

집 밖에서도 제어/알림을 받으려면 둘 중 하나를 권장합니다 (포트포워딩 비권장):

- **Home Assistant Cloud (Nabu Casa)**: 유료, 설정 → Home Assistant Cloud에서
  가입만 하면 끝. 가장 간단.
- **Tailscale VPN**: 무료. 라즈베리파이(또는 HA)와 스마트폰에 Tailscale 설치 후
  같은 tailnet으로 묶고, HA 앱의 외부 주소에 Tailscale IP 입력.

## 운영 팁

- **고정 IP**: 공유기 관리 페이지에서 라즈베리파이 MAC 주소로 IP를 수동 할당해
  두세요 (IP가 바뀌면 HA의 MQTT 연결이 끊어집니다).
- 서비스 관리: `sudo systemctl status|restart|stop sds_wallpad`
- 문제 발생 시: [`docs/troubleshooting.md`](docs/troubleshooting.md)

## 저장소 구성

```
raspberrypi/
  setup.sh                   # 원커맨드 설치 스크립트 (라즈베리파이에서 실행)
  options_standalone.json    # sds_wallpad 설정 템플릿
  sds_wallpad.service        # systemd 서비스 템플릿
  check_rs485.sh             # RS485 결선/신호 진단
  install_homeassistant.sh   # (선택) HA Container 겸용 설치
homeassistant/
  automations_example.yaml   # 공동현관/초인종 푸시 알림 + 원격 문열기 자동화
docs/
  Samsung_Wallpad_HomeAssistant_PRD.pdf   # 기준 문서
  troubleshooting.md         # 문제 해결 가이드
termux/                      # (레거시) 갤럭시 S7 Edge + Termux 방식
```

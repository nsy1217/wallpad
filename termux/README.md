# (레거시) 삼성 SDS 월패드 → Home Assistant 연동 (Galaxy S7 Edge 서버)

> **이 방식은 더 이상 사용하지 않는 레거시 문서입니다.**
> 현재 구성(라즈베리파이 3B+ 기반)은 [저장소 루트 README](../README.md)를 참고하세요.

갤럭시 S7 Edge + Termux를 24시간 RS485 브리지 서버로 사용하여, 삼성 SDS 월패드의
RS485 신호를 MQTT로 변환해 Home Assistant에서 조명·난방·환기·가스밸브·에너지
사용량 등을 제어/모니터링하는 프로젝트입니다.

기술명세서: `docs/Galaxy_S7Edge_SmartHome_Server_Specification_v2.pdf` 기반
연동 엔진: [n-andflash/ha_addons — sds_wallpad](https://github.com/n-andflash/ha_addons) (standalone 모드)

## 전체 구조

```
[월패드 (삼성 SDS)]
   │  RS485 (A+/B-/GND, 9600bps)   ※ 12V VCC 선은 절대 연결 금지
   ▼
[USB to RS485 컨버터]
   ▼
[USB 2.0 멀티허브 (유선랜 + 외부전원 5V)]
   ▼ OTG
[갤럭시 S7 Edge / Termux]  ── sds_wallpad (standalone) ──▶ MQTT 발행/구독
   │  유선랜 (고정 IP 예: 192.168.0.100)
   ▼
[공유기] ──▶ [Home Assistant + Mosquitto broker]
                └─ MQTT discovery로 기기 자동 등록 → 대시보드/자동화에서 제어
```

## 진행 순서 (뭐부터 해야 하나)

| 단계 | 내용 | 소요물 |
|------|------|--------|
| 1 | **Home Assistant 쪽 준비** — Mosquitto broker 애드온 설치 + MQTT 통합 구성 (하드웨어 없이 지금 바로 가능) | HA 인스턴스 |
| 2 | **하드웨어 결선** — 분배 커플러로 월패드 신호선 분기 → 테스터기로 전압 계측 → A+/B-/GND 결선, **12V VCC는 절연테이프로 마감** | 커플러, 테스터기, RS485 컨버터 |
| 3 | **S7 Edge 소프트웨어** — F-Droid에서 Termux 설치 → `termux/setup.sh` 실행 | S7 Edge, OTG 허브 |
| 4 | **설정 및 구동** — `options_standalone.json`에 시리얼 경로·MQTT 정보 입력 → 실행 → HA에서 `sds_wallpad` 기기 자동 등록 확인 | — |
| 5 | **상시 운영 안정화** — 공유기에서 고정 IP 지정, wake-lock, 부팅 자동시작, 배터리 충전 제한(80~85%) | — |

각 단계 상세는 아래 및 `docs/troubleshooting.md` 참고.

---

## 1단계: Home Assistant 준비

1. **Mosquitto broker 설치**: 설정 → 애드온 → 애드온 스토어 → "Mosquitto broker" 설치.
   Configuration에 로그인 계정 추가:
   ```yaml
   logins:
     - username: wallpad
       password: <원하는_비밀번호>
   ```
2. **MQTT 통합 구성요소 추가**: 설정 → 기기 및 서비스 → 통합구성요소 추가 → "MQTT"
   → 브로커 주소(HA IP), 위에서 만든 계정 입력.
3. MQTT 통합 옵션에서 **"새로 추가된 구성요소를 활성화(discovery)"가 켜져 있는지 확인**
   — sds_wallpad는 MQTT discovery로 기기를 자동 등록하므로 YAML 수정이 필요 없습니다.

## 2단계: 하드웨어 결선

분배 커플러(Coms CP107 등)로 월패드 신호선을 분기한 뒤, **테스터기로 GND 대비 전압을
계측**해서 아래 표에 따라 RS485 컨버터 터미널에 체결합니다.

| 전압 계측 범위 (GND 대비) | 역할 | 컨버터 단자 |
|---|---|---|
| 3.0V ~ 4.5V 요동 | RS-485 A (+) | A+ |
| 1.5V ~ 2.5V 요동 | RS-485 B (−) | B− |
| 0V 기준 전위 | GND | GND |
| **12V~15V 고정** | **전원선 (VCC)** | **⚠️ 절대 연결 금지 — 절연테이프 마감** |

> ⚠️ 12V VCC를 컨버터/허브에 연결하면 스마트폰과 허브 회로가 즉시 파손됩니다.

전원 구성: 멀티허브의 외부 전원 포트에 5V 충전기를 연결하면 S7 Edge 충전과
USB 데이터 통신(RS485 + 이더넷)이 동시에 동작합니다(OTG 패스스루).

## 3단계: S7 Edge 소프트웨어 설치

1. 스마트폰 브라우저로 [F-Droid](https://f-droid.org) 접속 → **Termux** APK 설치
   (플레이스토어 버전은 오류가 있으므로 사용 금지).
2. 같은 방법으로 **Termux:Boot**(부팅 자동시작), **Termux:API**(선택) 설치.
3. Termux 실행 후 이 저장소의 설치 스크립트 실행:
   ```sh
   pkg install -y curl
   curl -fsSL https://raw.githubusercontent.com/nsy1217/wallpad/main/termux/setup.sh | bash
   ```
   (또는 저장소를 clone 후 `bash termux/setup.sh`)

스크립트가 하는 일: 패키지 설치 → `n-andflash/ha_addons` clone →
`run_standalone.sh` 1차 실행으로 `options_standalone.json` 생성 →
이 저장소의 템플릿/자동시작 스크립트 배치.

## 4단계: 설정 및 구동

`~/ha_addons/sds_wallpad/options_standalone.json` 에서 최소 아래 항목을 수정합니다
(템플릿: `termux/options_standalone.json`):

```json
{
  "serial_mode": "serial",
  "serial": { "port": "/dev/ttyUSB0", "baudrate": 9600 },
  "mqtt": { "server": "홈어시스턴트_IP", "port": 1883, "user": "wallpad", "passwd": "비밀번호" }
}
```

- 장치가 인식되지 않으면 `/dev/ttyUSB0` → `/dev/ttyACM0` 로 변경해봅니다.
- **비루팅 기기에서 `/dev/ttyUSB0` 접근이 안 될 수 있습니다** — 이 경우
  `docs/troubleshooting.md`의 "시리얼 포트 접근" 항목을 참고하세요 (termux-usb 프록시
  또는 EW11 socket 모드 대안).

구동:
```sh
bash ~/wallpad/termux/start_wallpad.sh
```

정상 동작 시 로그에 월패드 패킷 파싱 내용이 출력되고, HA의
설정 → 기기 및 서비스 → MQTT 에 **sds_wallpad 기기가 자동 생성**됩니다.

## 5단계: 상시 운영 안정화

- **고정 IP**: S7 Edge 설정 → 연결 → 기타 연결 설정 → 이더넷에서 IP 확인 후,
  공유기 관리 페이지(ipTIME: 192.168.0.1 → 고급 설정 → 네트워크 관리 → 내부 네트워크
  설정)에서 MAC 주소 수동 등록으로 고정 IP(예: 192.168.0.100) 지정.
- **자동시작**: Termux:Boot 설치 후 재부팅 1회 — `setup.sh`가 `~/.termux/boot/`에
  시작 스크립트를 배치해 둡니다. wake-lock도 자동 획득합니다.
- **배터리 보호**: 케이스 제거 후 단자함 내 공중 거치, 충전 제한(80~85%) 옵션 활성화
  (스웰링 방지).

## 저장소 구성

```
termux/
  setup.sh                  # Termux 원커맨드 설치 스크립트
  start_wallpad.sh          # wake-lock + 엔진 실행 (죽으면 자동 재시작)
  options_standalone.json   # 설정 템플릿
  boot/start-wallpad.sh     # Termux:Boot 자동시작 스크립트
docs/
  troubleshooting.md        # 문제 해결 (시리얼 접근 권한, MQTT, 패킷 덤프 등)
```

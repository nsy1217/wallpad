# 문제 해결 가이드 (라즈베리파이 3B+)

증상별로 순서대로 확인하세요. 서비스 로그 확인이 기본입니다:

```sh
journalctl -u sds_wallpad -f        # 실시간 로그
sudo systemctl status sds_wallpad   # 서비스 상태
```

## 1. 월패드 신호가 읽히지 않음 (로그 무응답)

PRD 트러블슈팅 표의 1번 항목입니다.

1. **결선 진단 스크립트 실행**:
   ```sh
   bash wallpad/raspberrypi/check_rs485.sh
   ```
   패킷 덤프(`a15a`, `ac..`, `b0..` 등 반복)가 보이면 결선은 정상입니다.
2. 아무것도 안 나오면 **A+/B- 선을 서로 바꿔** 연결해봅니다
   (반대로 물려도 파손되지 않습니다).
3. 컨버터 **딥스위치가 [RS485] 위치**인지 확인.
4. 게이트웨이 **485_2 포트**에 RJ45가 완전히 꽂혔는지 확인.
5. 덤프는 나오는데 체크섬 오류가 반복되면 `options_standalone.json`의
   baudrate(9600) / parity("E") 확인.

## 2. `/dev/ttyUSB0` 이 없거나 Permission denied

- 장치 인식 확인:
  ```sh
  ls /dev/ttyUSB* /dev/ttyACM*
  ```
  `/dev/ttyACM0` 으로 잡히면 `options_standalone.json`의 `serial.port`를 수정 후
  `sudo systemctl restart sds_wallpad`.
- 아무것도 없으면 컨버터를 다른 USB 포트에 꽂아보고, `dmesg | tail`로 인식
  메시지(ch341/cp210x 등)를 확인.
- **Permission denied**: dialout 그룹 권한은 재로그인 후 적용됩니다.
  setup.sh 실행 후 한 번 로그아웃했다가 다시 SSH 접속(또는 재부팅)하세요.
  ```sh
  groups        # dialout 이 포함되어 있어야 함
  ```

## 3. 서비스가 자꾸 죽거나 부팅 후 안 뜸

PRD 표의 "PM2 프로세스 중단" 항목에 해당합니다. 이 구성은 PM2 대신 systemd를
사용하므로 아래로 확인합니다:

```sh
sudo systemctl is-enabled sds_wallpad   # enabled 여야 부팅 자동시작
sudo systemctl enable sds_wallpad       # 아니라면 등록
journalctl -u sds_wallpad -b            # 이번 부팅의 전체 로그
```

크래시 시 5초 후 자동 재시작되도록 설정되어 있습니다. 반복 크래시라면 로그의
마지막 에러(시리얼 포트 없음, MQTT 인증 실패 등)를 확인하세요.

## 4. MQTT 연결 실패 / HA에 기기가 안 생김

- 브로커 동작 확인 (라즈베리파이에서):
  ```sh
  sudo systemctl status mosquitto
  mosquitto_sub -h 127.0.0.1 -u wallpad -P '비밀번호' -t 'sds/#' -v
  ```
  월패드 상태 토픽이 흘러나오면 중계는 정상 — HA 쪽 설정 문제입니다.
- HA의 MQTT 통합에 **라즈베리파이 IP**와 `wallpad` 계정이 정확히 입력됐는지,
  discovery(새 구성요소 자동 추가)가 켜져 있는지 확인.
- 계정 오류 시 비밀번호 재설정:
  ```sh
  sudo mosquitto_passwd -b /etc/mosquitto/passwd wallpad '새비밀번호'
  sudo systemctl restart mosquitto
  # options_standalone.json 의 mqtt.passwd 도 같이 수정 후
  sudo systemctl restart sds_wallpad
  ```

## 5. 공동현관/초인종/문열기가 동작하지 않음

- `intercom_mode: "on"` 상태에서, 평상시 RS485 덤프에 `A15A`~`A65A` 중 하나가
  보여야 합니다. 기본값은 `A45A` — 다르게 보이면 `rs485.intercom_header`를
  실제 값으로 수정하세요.
- 공동현관 문열기 스위치는 **초인종이 울린 동안에만 활성화**됩니다
  (평소에는 "사용 불가"로 표시되는 것이 정상).
- 통화 시작 직후 문열림이 무시되면 `rs485.intercom_delay: true` 설정.

## 6. 엘리베이터 호출이 실패하거나 오래 걸림

- `entrance_mode: "minimal"`은 기존 현관 스위치를 그대로 둔 채 끼어드는
  방식이라 성공률이 낮고 수십 초 걸릴 수 있습니다 (`max_retry` 조정 가능).
- 확실하게 하려면 기존 현관 스위치(일괄소등/가스차단 스위치)의 RS485 연결을
  분리하고 `entrance_mode: "full"`로 변경합니다. 디스플레이 달린 신형
  스위치면 `"new"`. 상세: [업스트림 설정 가이드](https://github.com/n-andflash/ha_addons/tree/master/sds_wallpad#entrance_mode-off--minimal--full)
- 명령이 간헐적으로 무시되면 `rs485.early_response`를 0~3 사이에서 조정.

## 7. 외부에서 HA 접속 불가

PRD 표의 3번 항목 — 포트포워딩 대신 아래를 권장합니다:

- **Home Assistant Cloud (Nabu Casa)**: HA 설정 → Home Assistant Cloud 가입.
- **Tailscale**: 라즈베리파이(HA 겸용 시)와 폰에 설치:
  ```sh
  curl -fsSL https://tailscale.com/install.sh | sh
  sudo tailscale up
  ```
  HA Companion 앱의 외부 URL에 `http://<Tailscale IP>:8123` 입력.

## 8. 원시 패킷 덤프 (주차 알림 등 미지원 기능 분석)

`options_standalone.json`에서 `rs485.dump_time: 60` 설정 후 재시작하면 60초간
원시 패킷이 로그에 기록됩니다. 분석이 끝나면 0으로 되돌리세요.

## 추가 지원

- 업스트림 이슈: https://github.com/n-andflash/ha_addons/issues
  (로그 파일과 설정 내용(비밀번호 제외) 첨부)
- 한국 HA 커뮤니티: https://cafe.naver.com/koreassistant

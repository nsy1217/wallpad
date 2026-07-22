#!/data/data/com.termux/files/usr/bin/bash
# Termux:Boot 자동시작 스크립트 — 기기 부팅 시 월패드 서버를 백그라운드로 실행
termux-wake-lock
nohup "$HOME/wallpad/termux/start_wallpad.sh" > /dev/null 2>&1 &

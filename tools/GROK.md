# Grok 사용량 연동

TokenDot은 Grok에 직접 접속하지 않습니다. 로컬 파일 `grok.json`을 읽어 주간 사용률을 표시하고, 이 파일을 채우는 일은 사용자 몫입니다. `tools/update-grok-json.sh`는 그 파일을 올바른 형식으로 써 주는 스크립트입니다.

아래 값은 모두 가상입니다.

## 사용법

```sh
tools/update-grok-json.sh <weekly_used_percent> <weekly_resets_at> [plan] [source]

tools/update-grok-json.sh 42.5 2030-01-22T09:00:00+09:00
tools/update-grok-json.sh 42.5 2030-01-22T09:00:00+09:00 Example manual
```

- `weekly_used_percent`: 0 이상 100 이하 숫자. `%` 기호 없이 씁니다.
- `weekly_resets_at`: 초와 시간대가 있는 ISO 8601. `+09:00`, `+0900`, `Z`를 받고, 파일에는 `+09:00` 꼴로 저장합니다. 소수 초는 받지 않습니다.
- `plan`: 생략하면 `Grok`. `source`: 생략하면 `manual`. 둘 다 빈 문자열은 안 됩니다.
- `updated_at`은 실행 시각으로 자동 기록됩니다.
- 검증에 실패하면 기존 파일을 건드리지 않습니다. 쓸 때는 같은 폴더의 임시 파일에 쓴 뒤 한 번에 교체합니다.
- `python3`가 필요합니다 (Xcode Command Line Tools에 포함).

## 파일 형식

기본 위치: `~/Library/Application Support/TokenDot/grok.json`

```json
{
  "weekly_used_percent": 42.5,
  "weekly_resets_at": "2030-01-22T09:00:00+09:00",
  "updated_at": "2030-01-17T12:00:00+09:00",
  "plan": "Example",
  "source": "manual"
}
```

다섯 필드가 모두 있어야 합니다. 하나라도 없거나 형식이 다르면 TokenDot은 Grok 행에 `데이터 없음`을 표시합니다. `updated_at`이 6시간보다 오래되면 지난 값으로 표시하고 최고 사용률 계산에서 뺍니다.

## 다른 위치 쓰기

`TOKENDOT_GROK_FILE`로 경로를 바꿉니다. 스크립트와 앱이 같은 규칙을 씁니다: 환경변수, 없으면 앱 설정값, 둘 다 없으면 기본 위치. 빈 값은 기본 위치입니다.

```sh
# 터미널에서 한 번만
TOKENDOT_GROK_FILE=/tmp/grok-test.json tools/update-grok-json.sh 42.5 2030-01-22T09:00:00+09:00

# Finder나 로그인 항목으로 뜨는 앱은 셸 환경변수를 받지 못하므로 앱 설정에 저장
defaults write local.tokendot.app TOKENDOT_GROK_FILE "~/tokendot/grok.json"
# 변경 후 TokenDot을 다시 실행. 되돌리기:
defaults delete local.tokendot.app TOKENDOT_GROK_FILE
```

## 주기적으로 갱신하기

사용률과 초기화 시각을 가져오는 명령은 직접 준비해야 합니다. 아래 예시는 그 명령이 `~/bin/my-grok-usage`이고 `42.5 2030-01-22T09:00:00+09:00` 한 줄을 출력한다고 가정합니다. 저장소는 `~/token-dot`에 있다고 가정합니다.

먼저 둘을 잇는 `~/bin/tokendot-grok-refresh`를 만들고 `chmod +x` 합니다.

```sh
#!/bin/sh
set -eu
line=$("$HOME/bin/my-grok-usage")
set -- $line
exec "$HOME/token-dot/tools/update-grok-json.sh" "$1" "$2" Example scheduled
```

가져오기에 실패하면 파일을 쓰지 않으므로 `updated_at`이 그대로 남고, 6시간 뒤 TokenDot이 지난 값으로 표시합니다.

### cron

`crontab -e`:

```cron
*/30 * * * * $HOME/bin/tokendot-grok-refresh >/dev/null 2>&1
```

### launchd

`~/Library/LaunchAgents/local.tokendot.grok.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>local.tokendot.grok</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/sh</string>
    <string>-c</string>
    <string>exec "$HOME/bin/tokendot-grok-refresh"</string>
  </array>
  <key>StartInterval</key><integer>1800</integer>
  <key>RunAtLoad</key><true/>
</dict>
</plist>
```

```sh
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/local.tokendot.grok.plist
launchctl bootout gui/$(id -u)/local.tokendot.grok   # 끄기
```

### 에이전트 루틴

이 Mac에서 주기 실행되는 에이전트(루틴, 예약 작업)를 쓴다면 지시문에 스크립트 호출만 넣으면 됩니다. 클라우드에서 도는 루틴은 이 Mac의 파일을 쓸 수 없습니다.

```text
Grok 주간 사용률과 초기화 시각을 확인한 뒤 다음을 실행해.
~/token-dot/tools/update-grok-json.sh <사용률> <초기화 시각 ISO 8601> Example routine
값을 확인하지 못하면 추측하지 말고 아무것도 실행하지 마.
```

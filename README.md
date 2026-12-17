![TokenDot](docs/assets/hero.png)

# TokenDot

[![License: MIT](https://img.shields.io/github/license/ruddus11/token-dot)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ruddus11/token-dot)](https://github.com/ruddus11/token-dot/releases)
[![CI](https://github.com/ruddus11/token-dot/actions/workflows/ci.yml/badge.svg)](https://github.com/ruddus11/token-dot/actions/workflows/ci.yml)

한국어 | [English](README.en.md)

macOS 노치에 붙어 계정별 AI 사용 한도를 보여주는 위젯입니다. Claude, Codex, Antigravity(Gemini), Grok의 5시간·주간 사용률과 초기화 시각을 한 패널에서 확인합니다. 비용이나 예산은 계산하지 않습니다.

## 주요 기능

- 접힌 노치에는 유효한 기록 중 가장 높은 사용률이 표시됩니다.
- 노치를 클릭하거나 잠시 마우스를 올리면 계정별 패널이 펼쳐집니다. 밖을 클릭하거나 포인터를 빼면 닫힙니다.
- 계정마다 5시간·주간(Codex는 30일 포함) 사용률, 초기화까지 남은 시간, 초기화 시각(Mac 현지 시간)을 보여줍니다.
- 사용률이 80% 이상이면 주황색, 100% 이상이면 붉은색으로 표시합니다.
- 조회에 실패하면 마지막 성공 값을 흐리게 남기고 실패 이유와 조회 시각을 함께 표시합니다.
- 패널 아래에서 로그인 시 자동 실행을 켜고 끌 수 있고, 오른쪽 위 전원 아이콘으로 종료합니다.
- 노치가 있는 화면에서는 노치에, 없는 화면에서는 기본 화면 상단 중앙에 붙습니다.

<p>
  <img src="docs/assets/panel.png" alt="펼친 패널" width="520">
</p>

접힌 모습:

<p>
  <img src="docs/assets/collapsed.png" alt="접힌 노치" width="520">
</p>

## 지원 계정

| 계정 | 읽는 곳 | 읽는 내용 |
|---|---|---|
| Claude / Claude 2 | 로그인 정보가 담긴 키체인 항목(없으면 `~/.claude-acct2/.credentials.json` 같은 계정 폴더의 파일)으로 Anthropic 사용량 API(`api.anthropic.com`) 조회 | 5시간·주간 사용률과 초기화 시각 |
| Codex / Codex 2 | `~/.codex/sessions`, `~/.codex2/sessions`의 JSONL 로그 | 가장 최근의 `token_count.rate_limits`. `window_minutes`로 5시간·주간·30일을 구분 |
| Antigravity (Gemini) | `~/.local/bin/agy usage --json` 실행 결과 | `Gemini Models`의 5시간·주간 한도 |
| Grok | `~/Library/Application Support/TokenDot/grok.json` | 주간 사용률과 초기화 시각 (5시간 한도 없음) |

Claude 2와 Codex 2는 두 번째 계정용입니다. Claude 2는 `~/.claude-acct2`, Codex 2는 `~/.codex2`를 기준으로 합니다.

Grok은 `grok.json` 파일이 있어야 표시됩니다. 이 파일은 TokenDot이 만들지 않으므로 직접 갱신하는 별도 스크립트나 루틴이 필요합니다. 파일에는 `weekly_used_percent`(0~100), `weekly_resets_at`, `updated_at`, 비어 있지 않은 `plan`, `source`가 있어야 하며, 파일이 없거나 형식이 맞지 않으면 ‘데이터 없음’으로 나옵니다. `updated_at`이 6시간 넘게 지나면 ‘N시간 전’ 기록으로 표시하고 접힌 노치의 최대 사용률 계산에서 제외합니다.

```json
{
  "weekly_used_percent": 42.5,
  "weekly_resets_at": "2030-01-22T09:00:00+09:00",
  "updated_at": "2030-01-17T12:00:00+09:00",
  "plan": "SuperGrok",
  "source": "my-script"
}
```

Antigravity는 `agy`가 `~/.local/bin/agy`에 설치되어 있어야 합니다(경로는 환경변수로 바꿀 수 있습니다. 아래 ‘설정’ 참고).

Claude 사용량 조회에 쓰는 엔드포인트는 Anthropic 공개 문서에 없는 비공식 경로입니다. Anthropic이 바꾸거나 막으면 Claude 값이 조회되지 않을 수 있습니다.

Codex 값은 실시간 조회가 아니라 가장 최근 세션 로그에 기록된 값입니다. Codex를 한동안 쓰지 않았다면 오래된 값일 수 있고, 이 경우 ‘N일 전 기록’처럼 표시됩니다.

### Grok 값 갱신

`tools/update-grok-json.sh` 스크립트로 `grok.json`을 만들거나 갱신할 수 있습니다. 사용법은 [tools/GROK.md](tools/GROK.md)를 참고하세요. 위 예시의 값은 모두 가상입니다.

## 설치

요구사항은 macOS 14 이상입니다. 소스 빌드에는 Xcode의 Swift 도구도 필요합니다.

### 릴리스에서 받기

1. [Releases](https://github.com/ruddus11/token-dot/releases)에서 v0.1.0의 `TokenDot-0.1.0-macos.zip`을 받습니다.
2. 더블클릭해 압축을 풀고 `TokenDot.app`을 원하는 곳(예: `/Applications`)으로 옮깁니다.
3. 앱을 엽니다.

임시 서명(ad-hoc)만 되어 있고 Apple 공증을 받지 않았으므로, 처음 열 때 Gatekeeper가 막습니다. 아래 중 하나로 여세요.

- macOS 14 이하: Finder에서 앱을 오른쪽 클릭(또는 Control-클릭)하고 ‘열기’를 선택한 뒤 대화상자에서 다시 ‘열기’를 누릅니다.
- macOS 15 이상: 오른쪽 클릭 > 열기로는 더 이상 우회되지 않습니다. 앱을 한 번 열어 경고가 뜬 뒤 시스템 설정 > 개인정보 보호 및 보안 아래쪽의 해당 앱 항목에서 ‘그래도 열기’(영문 Open Anyway, OS 버전에 따라 문구가 조금 다를 수 있습니다)를 누르고 암호나 Touch ID로 확인합니다.
- 터미널: 격리 속성을 제거하면 경고 없이 열립니다. 경로는 실제 위치로 바꾸세요.

```sh
xattr -d com.apple.quarantine /Applications/TokenDot.app
```

### 소스에서 빌드

```sh
git clone https://github.com/ruddus11/token-dot.git
cd token-dot
./build.sh
open build/TokenDot.app
```

`build.sh`는 release 빌드 후 임시 서명(ad-hoc)한 `build/TokenDot.app`을 만듭니다. 실행하지는 않습니다. 이미 `build/TokenDot.app`이 있으면 휴지통으로 옮기고 새로 만든 앱으로 교체합니다.

## 설정

기본 경로가 다른 환경이면 다음 환경변수로 바꿀 수 있습니다.

| 환경변수 | 의미 | 기본값 |
|---|---|---|
| `TOKENDOT_AGY` | `agy` 실행 파일 | `~/.local/bin/agy` |
| `TOKENDOT_CLAUDE2_DIR` | 두 번째 Claude 설정 폴더 | `~/.claude-acct2` |
| `TOKENDOT_CODEX2_DIR` | 두 번째 Codex 폴더 | `~/.codex2` |
| `TOKENDOT_GROK_FILE` | `grok.json` 위치 | `~/Library/Application Support/TokenDot/grok.json` |

Finder나 로그인 항목으로 연 앱에는 셸(`.zshrc` 등)에서 설정한 환경변수가 전달되지 않습니다. 환경변수를 쓰려면 다음 중 하나를 쓰세요.

- 터미널에서 `open --env TOKENDOT_AGY=/path/to/agy /Applications/TokenDot.app`처럼 실행합니다. 이 방법은 그 실행에만 적용됩니다.
- `launchctl setenv TOKENDOT_AGY /path/to/agy`로 설정한 뒤 앱을 다시 엽니다. 이후 실행하는 앱에 전달되지만 재부팅하면 사라지므로, 계속 쓰려면 로그인 때 이 명령을 실행하는 LaunchAgent가 필요합니다.

앱 환경설정으로 지정하는 방법도 있습니다. 환경변수가 있으면 환경변수가 우선하고, 이 방법은 Finder나 로그인 항목으로 연 앱에도 유지됩니다. 키는 위 표의 환경변수 이름과 같습니다.

```sh
defaults write local.tokendot.app TOKENDOT_AGY /path/to/agy
```

해제하려면 다음과 같이 지웁니다.

```sh
defaults delete local.tokendot.app TOKENDOT_AGY
```

## 사용법

- 앱은 Dock 아이콘 없이 노치에만 나타납니다.
- 실행 직후, 잠자기에서 깨어날 때, 약 125초마다 다시 읽습니다. 패널을 열 때는 직전 조회 시작 후 60초가 지난 경우에만 다시 읽습니다.
- 조회 시각 옆 화살표로 수동 새로고침합니다.
- Antigravity는 15분 간격(실패 시 5분)으로 조회합니다. Claude는 약 110초 간격이며, 429 응답의 `Retry-After`를 따릅니다.
- 초기화 시각이 지났거나 기록된 기간보다 오래된 값은 ‘지난 기록’으로 구분합니다.
- 인자 없이 실행할 때만 위젯이 뜹니다. `--help`는 사용법만 출력합니다.

개발용 명령:

```sh
BIN=build/TokenDot.app/Contents/MacOS/TokenDot
"$BIN" --selftest   # 합성 데이터로 검사
"$BIN" --report     # 현재 사용량을 터미널에 출력
```

## 작동 방식

SwiftUI와 AppKit으로 만든 단일 실행 파일입니다.

- `Sources/TokenDot/Core`: 데이터 모델, 계정별 조회, Codex JSONL 파서, 갱신 주기, 조회 결과 캐시
- `Sources/TokenDot/UI`: 노치 위치 계산, 창과 이벤트 처리, 행 레이아웃

Codex는 로그의 끝에서부터 가장 최근의 유효한 `rate_limits`만 읽고, 없는 기간을 과거 기록으로 채우지 않습니다. Claude와 Antigravity는 조회 결과(사용률과 시각)만 `~/Library/Application Support/TokenDot/cache/`에 저장해 앱과 `--report`가 공유하며, 간격 안에서는 다시 조회하지 않습니다.

## 하지 않는 일

- 계정 전환이나 작업 분배를 하지 않습니다. 사용률을 보여 줄 뿐 어떤 계정을 쓸지는 정하지 않습니다.
- 비용이나 예산을 계산하지 않습니다.
- 로그인, 토큰 갱신을 하지 않습니다. 각 도구(Claude, Codex, `agy`)에는 직접 로그인해 두어야 합니다.
- Grok 값을 직접 가져오지 않습니다. `grok.json`을 갱신하는 일은 사용자 몫입니다.

## 개인정보

- 이 Mac에 있는 로컬 데이터만 읽습니다. 위에 적은 로그 파일, 키체인 항목, `grok.json`, `agy` 출력이 전부입니다.
- 로그인 정보(토큰)는 파일, 로그, 리포트, 캐시에 저장하지 않습니다. Claude 토큰은 키체인(또는 계정 폴더의 `.credentials.json`)에서 읽어 요청 한 번에만 쓰고, 만료 여부만 확인합니다. 토큰 갱신이나 로그인 명령은 실행하지 않습니다.
- TokenDot이 직접 보내는 네트워크 요청은 Claude 사용량 조회(`https://api.anthropic.com/api/oauth/usage`) 하나뿐입니다. 쿠키와 캐시를 쓰지 않는 임시 세션으로 보내고 리다이렉트는 따르지 않습니다. 그 외 서버로 데이터를 보내지 않습니다.
- Antigravity 조회는 `agy`를 실행하는 방식이라, `agy`가 자체적으로 하는 통신은 TokenDot이 제어하지 않습니다. TokenDot은 `agy usage --json`만 실행하고, 브라우저나 로그인 창이 열리지 않도록 sandbox 안에서 실행합니다.
- 사용 통계나 분석 정보를 수집하지 않습니다.

## 라이선스

MIT License. [LICENSE](LICENSE) 파일에 전문이 있습니다.

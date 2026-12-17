![TokenDot: 노치에 펼쳐진 계정별 사용 한도 패널](docs/assets/hero.png)

# TokenDot

[![License: MIT](https://img.shields.io/github/license/ruddus11/token-dot)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ruddus11/token-dot)](https://github.com/ruddus11/token-dot/releases)
[![CI](https://github.com/ruddus11/token-dot/actions/workflows/ci.yml/badge.svg)](https://github.com/ruddus11/token-dot/actions/workflows/ci.yml)

한국어 | [English](README.en.md)

macOS 노치에 붙어 계정별 AI 사용 한도를 보여주는 위젯입니다. Claude, Codex, Antigravity(Gemini), Grok의 5시간·주간 사용률과 초기화 시각을 한 패널에서 확인합니다. 비용이나 예산은 계산하지 않습니다.

- [만든 이유](#만든-이유)
- [화면과 기능](#화면과-기능)
- [지원 계정](#지원-계정)
- [설치](#설치)
- [설정](#설정)
- [사용법](#사용법)
- [하지 않는 일](#하지-않는-일)
- [개인정보와 보안](#개인정보와-보안)
- [문제 해결과 FAQ](#문제-해결과-faq)
- [검토 중인 것](#검토-중인-것)
- [기여](#기여)
- [변경 기록](#변경-기록)
- [라이선스](#라이선스)

## 만든 이유

AI 코딩 도구를 여러 계정으로 쓰면 한도도 여러 개이고, 확인하는 곳도 CLI 명령, 로그 파일, 웹 페이지로 제각각입니다. 한 계정이 95%까지 찼다는 걸 요청이 실패한 뒤에야 알게 되는 일이 잦습니다.

TokenDot은 이미 이 Mac에 있는 기록을 읽어, 항상 보이는 노치 한 곳에 숫자를 모아 둡니다. 접힌 노치에는 계정 전체에서 가장 높은 사용률이 나오고, 펼치면 계정별로 나뉘어 보입니다.

## 화면과 기능

### 접기와 펼치기

노치를 클릭하거나 잠시 마우스를 올리면 계정별 패널이 펼쳐집니다. 밖을 클릭하거나 포인터를 빼면 닫힙니다. 노치가 있는 화면에서는 노치에, 없는 화면에서는 기본 화면 상단 중앙에 붙습니다.

<p>
  <img src="docs/assets/demo.gif" alt="접힌 노치가 계정별 패널로 펼쳐졌다가 다시 접히는 모습" width="560">
</p>

### 펼친 패널

계정마다 5시간·주간(Codex는 30일 포함) 사용률, 초기화까지 남은 시간, 초기화 시각(Mac 현지 시간)을 보여줍니다. 오른쪽 위에는 조회 시각, 새로고침 화살표, 종료용 전원 아이콘이 있습니다.

<p>
  <img src="docs/assets/panel.png" alt="계정 여섯 개의 사용률이 한 줄씩 나열된 펼친 패널" width="720">
</p>

### 접힌 노치와 색

접힌 노치에는 유효한 기록 중 가장 높은 사용률이 표시됩니다. 사용률이 80% 이상이면 주황색, 100% 이상이면 붉은색입니다. 아래 그림은 위에서부터 42%, 87%, 100%입니다.

<p>
  <img src="docs/assets/collapsed.png" alt="접힌 노치의 세 가지 상태: 평소 42%, 주황 87%, 붉은색 100%" width="500">
</p>

### 조회에 실패했을 때

조회가 일시적으로 막히면 마지막 성공 값을 흐리게 남기고, 이유와 그 값을 읽은 시각을 이름 아래에 적습니다. 아래 그림은 Claude가 429(조회 제한), Claude 2가 일시 오류로 실패한 경우입니다. Antigravity 행은 정상입니다.

<p>
  <img src="docs/assets/state-held.png" alt="조회 제한과 조회 실패로 마지막 값이 흐리게 남은 행" width="500">
</p>

### 값이 없을 때

로그인이 만료됐거나 파일이 없어 값을 한 번도 읽지 못했다면 ‘데이터 없음’과 이유를 보여주고, 어떻게 복구하는지도 한 줄로 알려줍니다.

<p>
  <img src="docs/assets/state-error.png" alt="로그인 만료, 로그인 필요, 데이터 없음 이유가 표시된 행" width="500">
</p>

### 오래된 기록

초기화 시각이 지났거나 기록된 기간보다 오래된 값은 ‘지난 기록’으로 구분하고, 흐리게 표시합니다. 최대 사용률 계산에서도 빠집니다.

<p>
  <img src="docs/assets/state-stale.png" alt="지난 기록과 며칠 전 기록으로 표시된 행" width="500">
</p>

### 로그인 시 자동 실행

패널 맨 아래 줄에서 로그인 시 자동 실행을 켜고 끕니다. 시스템 설정에서 허용이 필요하면 그렇게 표시합니다. 아래 그림은 위에서부터 꺼짐, 켜짐, 허용 필요입니다.

<p>
  <img src="docs/assets/state-login-item.png" alt="로그인 시 자동 실행 줄의 세 가지 상태" width="500">
</p>

위 그림의 숫자와 시각은 모두 합성한 가상 값입니다.

## 지원 계정

| 계정 | 읽는 곳 | 읽는 내용 |
|---|---|---|
| Claude / Claude 2 | 로그인 정보가 담긴 키체인 항목(없으면 `~/.claude-acct2/.credentials.json` 같은 계정 폴더의 파일)으로 Anthropic 사용량 API(`api.anthropic.com`) 조회 | 5시간·주간 사용률과 초기화 시각 |
| Codex / Codex 2 | `~/.codex/sessions`, `~/.codex2/sessions`의 JSONL 로그 | 가장 최근의 `token_count.rate_limits`. `window_minutes`로 5시간·주간·30일을 구분 |
| Antigravity (Gemini) | `~/.local/bin/agy usage --json` 실행 결과 | `Gemini Models`의 5시간·주간 한도 |
| Grok | `~/Library/Application Support/TokenDot/grok.json` | 주간 사용률과 초기화 시각 (5시간 한도 없음) |

Claude 2와 Codex 2는 두 번째 계정용입니다. Claude 2는 `~/.claude-acct2`, Codex 2는 `~/.codex2`를 기준으로 하며, 두 위치 모두 바꿀 수 있습니다([설정](#설정) 참고).

참고:

- Claude 사용량 조회에 쓰는 엔드포인트는 Anthropic 공개 문서에 없는 비공식 경로입니다. Anthropic이 바꾸거나 막으면 Claude 값이 조회되지 않을 수 있습니다.
- Codex 값은 실시간 조회가 아니라 가장 최근 세션 로그에 기록된 값입니다. Codex를 한동안 쓰지 않았다면 오래된 값일 수 있고, 이 경우 ‘N일 전 기록’처럼 표시됩니다.
- Antigravity는 `agy`가 `~/.local/bin/agy`에 설치되어 있어야 합니다. 경로는 아래 설명대로 바꿀 수 있습니다.
- 초기화 시각이 지났거나 기록된 기간보다 오래된 값은 ‘지난 기록’으로 구분합니다.

### Grok

TokenDot은 Grok에 접속하지 않습니다. `grok.json` 파일을 읽을 뿐이고, 이 파일을 최신으로 유지하는 건 사용자의 몫입니다. 파일에는 `weekly_used_percent`(0~100), `weekly_resets_at`, `updated_at`, 비어 있지 않은 `plan`, `source`가 있어야 하며, 파일이 없거나 형식이 맞지 않으면 ‘데이터 없음’으로 나옵니다. `updated_at`이 6시간 넘게 지나면 ‘N시간 전’ 기록으로 표시하고 접힌 노치의 최대 사용률 계산에서 제외합니다.

```json
{
  "weekly_used_percent": 42.5,
  "weekly_resets_at": "2030-01-22T09:00:00+09:00",
  "updated_at": "2030-01-17T12:00:00+09:00",
  "plan": "SuperGrok",
  "source": "my-script"
}
```

위 예시의 값은 모두 가상입니다.

`tools/update-grok-json.sh`가 이 파일을 올바른 형식으로 씁니다. 인자를 검사하고, 같은 폴더의 임시 파일에 쓴 뒤 교체하므로 실패해도 기존 파일은 그대로 남습니다. `python3`가 필요합니다.

```sh
tools/update-grok-json.sh 42.5 2030-01-22T09:00:00+09:00 SuperGrok my-script
```

인자는 `<weekly_used_percent> <weekly_resets_at> [plan] [source]`입니다. `plan` 기본값은 `Grok`, `source` 기본값은 `manual`이고, `updated_at`은 실행한 시각으로 들어갑니다. 실제 파일을 건드리지 않고 시험하려면 `TOKENDOT_GROK_FILE`을 임시 경로로 지정하세요.

```sh
TOKENDOT_GROK_FILE=/tmp/grok-test.json tools/update-grok-json.sh 42.5 2030-01-22T09:00:00+09:00
```

파일 형식, cron·launchd 예시, 예약 에이전트에서 실행하는 방법은 [tools/GROK.md](tools/GROK.md)에 있습니다.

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

값을 바꾼 뒤에는 TokenDot을 다시 실행하세요.

## 사용법

- 앱은 Dock 아이콘 없이 노치에만 나타납니다.
- 실행 직후, 잠자기에서 깨어날 때, 약 125초마다 다시 읽습니다. 패널을 열 때는 직전 조회 시작 후 60초가 지난 경우에만 다시 읽습니다.
- 조회 시각 옆 화살표로 수동 새로고침합니다.
- Antigravity는 15분 간격(실패 시 5분)으로 조회합니다. Claude는 약 110초 간격이며, 429 응답의 `Retry-After`를 따릅니다.
- 인자 없이 실행할 때만 위젯이 뜹니다. `--help`는 사용법만 출력합니다.

개발용 명령:

```sh
BIN=build/TokenDot.app/Contents/MacOS/TokenDot
"$BIN" --selftest   # 합성 데이터로 검사
"$BIN" --report     # 현재 사용량을 터미널에 출력
```

### 작동 방식

SwiftUI와 AppKit으로 만든 단일 실행 파일입니다.

- `Sources/TokenDot/Core`: 데이터 모델, 계정별 조회, Codex JSONL 파서, 갱신 주기, 조회 결과 캐시
- `Sources/TokenDot/UI`: 노치 위치 계산, 창과 이벤트 처리, 행 레이아웃

Codex는 로그의 끝에서부터 가장 최근의 유효한 `rate_limits`만 읽고, 없는 기간을 과거 기록으로 채우지 않습니다. Claude와 Antigravity는 조회 결과(사용률과 시각)만 `~/Library/Application Support/TokenDot/cache/`에 저장해 앱과 `--report`가 공유하며, 간격 안에서는 다시 조회하지 않습니다.

## 하지 않는 일

- 계정 전환이나 작업 분배를 하지 않습니다. 사용률을 보여 줄 뿐 어떤 계정을 쓸지는 정하지 않습니다.
- 비용이나 예산을 계산하지 않습니다.
- 로그인, 토큰 갱신을 하지 않습니다. 각 도구(Claude, Codex, `agy`)에는 직접 로그인해 두어야 합니다.
- Grok 값을 직접 가져오지 않습니다. `grok.json`을 갱신하는 일은 사용자 몫입니다.

## 개인정보와 보안

- 이 Mac에 있는 로컬 데이터만 읽습니다. 위에 적은 로그 파일, 키체인 항목, `grok.json`, `agy` 출력이 전부입니다.
- 로그인 정보(토큰)는 파일, 로그, 리포트, 캐시에 저장하지 않습니다. Claude 토큰은 키체인(또는 계정 폴더의 `.credentials.json`)에서 읽어 요청 한 번에만 쓰고, 만료 여부만 확인합니다. 토큰 갱신이나 로그인 명령은 실행하지 않습니다.
- TokenDot이 직접 보내는 네트워크 요청은 Claude 사용량 조회(`https://api.anthropic.com/api/oauth/usage`) 하나뿐입니다. 쿠키와 캐시를 쓰지 않는 임시 세션으로 보내고 리다이렉트는 따르지 않습니다. 그 외 서버로 데이터를 보내지 않습니다.
- Antigravity 조회는 `agy`를 실행하는 방식이라, `agy`가 자체적으로 하는 통신은 TokenDot이 제어하지 않습니다. TokenDot은 `agy usage --json`만 실행하고, 브라우저나 로그인 창이 열리지 않도록 sandbox 안에서 실행합니다.
- 사용 통계나 분석 정보를 수집하지 않습니다.

취약점을 알리는 방법은 [SECURITY.md](SECURITY.md)를 참고하세요.

## 문제 해결과 FAQ

### macOS가 앱이 손상되었거나 확인되지 않은 개발자의 앱이라고 합니다

임시 서명(ad-hoc)이고 공증을 받지 않은 빌드라서 그렇습니다. [릴리스에서 받기](#릴리스에서-받기)의 순서를 따르세요. `xattr` 명령은 다운로드할 때 붙은 격리 표시를 지웁니다.

### 앱을 열었는데 아무것도 나타나지 않습니다

Dock 아이콘도 창도 없는 앱입니다. 노치(노치가 없으면 기본 화면 상단 중앙)를 보세요. 보이지 않으면 활동 모니터에서 TokenDot이 실행 중인지 확인하세요. 인자 없이 실행했을 때만 위젯이 뜹니다.

### Claude 행에 오류가 나거나 값이 오래됐습니다

TokenDot에는 아직 유효한 Claude 로그인이 필요합니다. Claude Code로 로그인한 뒤 다음 갱신을 기다리거나 새로고침 화살표를 누르세요. TokenDot은 토큰을 직접 갱신하지 않습니다. 사용량 엔드포인트가 비공식이라 Anthropic 쪽 변경으로 막힐 수도 있습니다. 실패한 행은 마지막 성공 값을 흐리게 남기고 이유와 시각을 함께 보여줍니다.

### 두 번째 Claude나 Codex 계정이 안 보입니다

Claude 2와 Codex 2는 `~/.claude-acct2`, `~/.codex2`를 봅니다. 두 번째 계정이 다른 곳에 있다면 [설정](#설정)대로 `TOKENDOT_CLAUDE2_DIR`, `TOKENDOT_CODEX2_DIR`을 지정하세요.

### Codex 값이 오래됐습니다

Codex 값은 가장 최근 세션 로그에서 읽습니다. Codex를 한 번 실행하면 갱신됩니다. 기간보다 오래된 값은 지난 기록으로 표시됩니다.

### Antigravity에 데이터가 없습니다

터미널에서 `agy usage --json`이 되는지, `agy`가 `~/.local/bin/agy`에 있는지 확인하세요. 다른 곳에 있다면 `TOKENDOT_AGY`를 지정합니다.

### Grok 행에 ‘데이터 없음’이 나옵니다

`grok.json`이 없거나 형식이 맞지 않는 경우입니다. [Grok](#grok)를 참고하세요.

### 환경변수를 지정했는데 적용되지 않습니다

Finder나 로그인 항목으로 연 앱은 셸 환경변수를 물려받지 않습니다. `defaults write local.tokendot.app <키> <값>`을 쓰거나 [설정](#설정)을 참고하세요.

### 어떻게 지우나요?

전원 아이콘으로 앱을 종료하고, 패널에서 로그인 시 자동 실행을 끈 뒤 `TokenDot.app`을 휴지통으로 옮깁니다. 데이터까지 지우려면 `~/Library/Application Support/TokenDot/`을 지우고, `defaults`로 지정한 `TOKENDOT_*` 키가 있다면 `defaults delete local.tokendot.app <키>`로 지웁니다.

## 검토 중인 것

약속이나 일정이 아니라, 필요성을 따져 보고 있는 항목입니다.

- Developer ID 서명과 공증. 되면 Gatekeeper 우회 단계가 필요 없어집니다.
- 서명된 릴리스가 생긴 뒤의 Homebrew cask.
- 영어 화면.

버그 제보와 요청은 [Issues](https://github.com/ruddus11/token-dot/issues)로 받습니다.

## 기여

버그 제보, 수정, 문서 보완을 환영합니다. 풀 리퀘스트 전에 빌드와 확인 방법은 [CONTRIBUTING.md](CONTRIBUTING.md)를 읽어 주세요. 이슈에 토큰이나 개인 로그를 올리지 마세요.

## 변경 기록

[CHANGELOG.md](CHANGELOG.md)를 참고하세요.

## 라이선스

MIT License. 전문은 [LICENSE](LICENSE)에 있습니다.

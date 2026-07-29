# osu!stable on macOS

[English](README.md) · **한국어** · [中文](README_ZH.md) · [日本語](README_JA.md)

macOS에서 **osu!stable** 을 CrossOver 보틀 안에 설치합니다. 손대기 까다로운
부분 — .NET 런타임, CJK 폰트 폴백, 제대로 된 `.app` 번들, `.osz` 파일 연결 —
까지 한 번에 처리합니다.

macOS 26 (Apple Silicon) + CrossOver 25.0.1 에서 테스트했습니다.

```sh
git clone https://github.com/tanso0126/osu-stable-macos
cd osu-stable-macos
./install.sh
```

설치가 끝나면 Launchpad 나 Spotlight 에서 **osu!stable** 을 실행하면 됩니다.


## 준비물

- macOS 11 이상, Intel 또는 Apple Silicon
- **[CrossOver](https://www.codeweavers.com/crossover)** — 유료, 14일 체험판 제공.
  Apple Silicon 에서는 24 이상을 권장합니다.
- Python 3 (macOS 기본 탑재). `fontTools` 와 `Pillow` 는 필요할 때 자동으로 설치됩니다.

CrossOver 는 상용 소프트웨어입니다. 이 프로젝트는 CodeWeavers 및 ppy 와
아무런 관련이 없습니다.

## 설치 스크립트가 하는 일

| 단계 | 설명 |
| --- | --- |
| 보틀 생성 | `cxbottle` 사용. CrossOver 25.x 의 GUI 는 `revealNewBottle` 에서 멈출 수 있습니다 |
| osu! 설치 | 공식 `osu!install.exe` 를 실행해 게임을 내려받습니다 |
| .NET 4.8 설치 | 내장된 wine-mono 로는 osu!stable 이 실행되지 않습니다 |
| CJK 폰트 고정 | Wine 의 폴백 체인이 찾는 이름으로 폰트 패밀리명을 바꿔 넣습니다 |
| `.app` 번들 생성 | AppleScript 애플릿, 아이콘은 `osu!.exe` 에서 추출 |
| 파일 형식 등록 | `.osz` / `.osk` / `.osr` 을 osu!stable 로 열도록 설정 |

모든 단계가 멱등(idempotent)이라, 다시 실행해도 이미 끝난 작업은 건너뜁니다.

### 옵션

```
./install.sh --lang ko          # CJK 폰트 팩: ko | ja | zh | none (기본: 자동 감지)
./install.sh --bottle myosu     # 보틀 이름 (기본: osu)
./install.sh --installer ./osu!install.exe
./install.sh --no-app           # .app 번들 생성 건너뛰기
./install.sh --no-fonts         # 폰트 설정 건너뛰기
./install.sh -y                 # 확인 없이 진행
```

## 이 프로젝트의 특징

**CrossOver GUI 를 전혀 거치지 않습니다.** 보틀 생성, 설치, 실행 모두
`cxbottle` 과 `wineloader` 를 직접 호출합니다. 교착이 발생하는 UI 코드 경로에는
아예 진입하지 않습니다.

**CJK 글자가 바뀌지 않습니다.** 새로 만든 보틀의 `windows/Fonts` 는 비어 있고,
글리프는 전부 macOS 에서 빌려옵니다. 그런데 Wine 은 `~/Library/Fonts` 의 모든
폰트를 등록하기 때문에, 한글이 엉뚱한 장식용 서체로 잡히고 재시작할 때마다
서체가 달라지기도 합니다. 이 스크립트는 폰트 파일 내부의 패밀리명을
`Gulim` / `MS Gothic` / `SimSun` — Wine 의 폴백 체인이 실제로 요청하는 이름 —
으로 다시 쓴 뒤 보틀에 설치하고, CrossOver 가 걸어둔 리다이렉션을 제거합니다.

**파일 연결이 실제로 동작합니다.** macOS 는 열려는 파일을 `argv` 가 아니라
Apple Event 로 전달하기 때문에, 셸 스크립트 번들은 파일을 그냥 무시합니다.
여기서 만드는 번들은 `on open` 핸들러를 가진 AppleScript 애플릿입니다.

## osu!lazer 에서 옮겨오기

lazer 는 모든 파일을 내용 해시 이름으로 저장하므로, `files/` 만 복사하면
아무 의미가 없습니다. `tools/lazer-migrate/` 의 스크립트는 `client.realm` 을
읽어 파일명↔해시 매핑을 복원하고, 실제 `Songs/` 폴더를 재구성하며,
기록을 `scores.db` 형식으로 변환합니다.

```sh
cd tools/lazer-migrate
npm install
node export-beatmaps.js --dry     # 미리보기
node export-beatmaps.js
node export-scores.js
```

두 게임 모두 먼저 종료하세요. 끝난 뒤 곡 선택 화면에서 <kbd>F5</kbd> 로
다시 스캔하면 됩니다.

주의할 점:

- 기록 변환은 **mania** 에서 정확합니다 (양쪽 모두 100만점 만점이고 판정이
  1:1 로 대응됩니다). 다른 룰셋은 근사치입니다.
- stable 에 대응하는 개념이 없는 모드는 빠집니다: `CL` `DC` `HO` `IN` `WU`
- 리플레이 파일도 복사되지만, lazer 리플레이는 stable 에서 제대로 재생되지
  않습니다. 기록 목록을 채우기 위한 용도입니다.
- `scores.db` 는 덮어쓰기 전에 `scores.db.bak` 으로 백업합니다.

## 알려진 한계

- 입력 지연이 네이티브 osu!lazer 보다 큽니다. 실력을 겨루는 플레이가 목적이면
  lazer 가 낫고, stable 은 스킨 감상용으로 쓰는 편이 좋습니다.
- 멀티플레이는 동작하지만 충분히 검증하지 못했습니다.
- CrossOver 자체 GUI 는 25.x 에서 여전히 불안정할 수 있습니다. 이건 상위
  프로젝트 문제입니다.

## 라이선스

MIT. [LICENSE](LICENSE) 참고.

osu! 는 © ppy Pty Ltd, CrossOver 는 © CodeWeavers 의 저작물입니다. Noto 폰트는
SIL Open Font License 를 따르며, 설치 시점에 내려받을 뿐 이 저장소에
재배포하지 않습니다.

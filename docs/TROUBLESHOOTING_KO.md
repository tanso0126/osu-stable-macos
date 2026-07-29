# 문제 해결

[English](TROUBLESHOOTING.md) · **한국어** · [中文](TROUBLESHOOTING_ZH.md) · [日本語](TROUBLESHOOTING_JA.md)

여기 적힌 것들은 Apple Silicon 맥 + CrossOver 25.0.1 환경에서 osu!stable 을
띄우는 동안 실제로 겪은 문제들입니다. 증상 → 원인 → 해결 순서로 정리했습니다.

---

## 보틀을 만들다가 CrossOver 가 멈춤

**증상.** 설치 도중 CrossOver 가 응답하지 않아 강제 종료해야 합니다. 크래시
리포트는 `installationCompleted -> revealNewBottle` 을 가리킵니다. 메인 스레드는
Python 의 GIL 을 기다리고, 작업 스레드는 메인 스레드를 기다리는 교착 상태입니다.
보틀은 만들어지지 않습니다.

**원인.** CrossOver 25.x 설치 화면의 버그입니다. 이전 세션에서 남은
`winedevice.exe` 프로세스가 있으면 훨씬 자주 발생합니다.

**해결.** 그래픽 화면을 쓰지 않습니다. `install.sh` 는 `cxbottle` 을 직접
호출합니다.

```sh
"$CX/bin/cxbottle" --bottle osu --create --template win10_64
```

먼저 남은 프로세스를 정리하세요.

```sh
pkill -9 -f winedevice.exe; pkill -9 -f wineserver
```

보틀이 만들어진 뒤에는 생성된 `.app` 으로만 실행하세요. 이 앱은 `wineloader` 를
직접 부르기 때문에 멈추는 코드 경로를 아예 지나가지 않습니다.

---

## `winewrapper.exe:error: cannot execute ...`

**증상.** winetricks(또는 Wine 을 자동으로 조작하는 스크립트)가 명령줄이 깨진 채
바로 실패합니다.

**원인.** `$CX/bin/wine` 은 Wine 실행 파일이 아니라 **Perl 래퍼**입니다. 환경변수
`CX_BOTTLE` 을 요구하고, 넘어가는 인자를 중간에 고쳐 씁니다. 그래서
`/q /c:install.exe /q` 처럼 따옴표가 들어간 인자가 망가집니다.

**해결.** 진짜 Mach-O 바이너리인 `$CX/bin/wineloader` 를 환경변수와 함께 직접
호출합니다.

```sh
CX_ROOT="$CX" WINEPREFIX="$BOTTLE" WINEDLLPATH="$CX/lib/wine" \
    "$CX/bin/wineloader" 'C:\osu!\osu!.exe'
```

`lib/dotnet.sh` 가 이 동작을 하는 작은 shim 디렉터리를 만들고 `PATH` 맨 앞에
놓아, winetricks 가 그것을 집도록 합니다.

---

## osu! 가 Mono 어서션을 내며 즉시 종료

**증상.**

```
* Assertion at mono/utils/mono-error.c:647,
  condition `error_code != MONO_ERROR_CLEANUP_CALLED_SENTINEL' not met
```

**원인.** CrossOver 에는 `wine-mono` 가 들어 있는데, osu!stable 은 그 위에서
동작하지 않습니다.

**해결.** 진짜 .NET Framework 4.8 을 설치합니다. `winetricks dotnet48` 이 .NET 4.0
을 먼저 받고, wine-mono 를 제거한 뒤 `"*mscoree"="native"` 를 설정합니다. 이
설정은 그대로 두세요. 지우면 다시 같은 오류가 납니다.

---

## 한국어·일본어·중국어가 네모(두부)로 보임

**증상.** CJK 글자가 전부 빈 사각형으로 나옵니다. 영문은 멀쩡합니다.

**원인.** `winetricks gdiplus_winxp` 는 `"*gdiplus"="native"` 를 설정하고
Windows XP 의 GDI+ 를 `drive_c/windows/syswow64/gdiplus.dll` 에 덮어씁니다. 이
네이티브 GDI+ 는 폰트를 스스로 찾기 때문에 CrossOver 가 macOS 폰트를 이어주는
경로에 닿지 못합니다. osu!stable 은 32비트라 syswow64 를 불러오므로 그대로
영향을 받습니다.

리눅스에서 많이 쓰는 설치 스크립트 **[osu-winello][winello]** 가 다음을 실행하기
때문에 특히 주의해야 합니다.

```
winetricks -q ... dotnet48 dotnet20 gdiplus_winxp meiryo dxvk win10
```

이 조합은 리눅스와 일본어 사용자를 기준으로 맞춰진 것입니다. macOS 에서는
`dotnet48` 만 있으면 되고, `gdiplus_winxp` 는 오히려 해가 되며, `meiryo` 에는
한글 글자가 아예 없습니다.

**해결.** `user.reg` 에서 `"*gdiplus"="native"` 를 지우고 원래 파일로 되돌립니다.

```sh
cp "$CX/lib/wine/i386-windows/gdiplus.dll" \
   "$BOTTLE/drive_c/windows/syswow64/gdiplus.dll"
```

`install.sh` 는 이 상태를 감지해 되돌릴지 물어봅니다.

[winello]: https://github.com/NelloKudo/osu-winello

---

## 게임을 켤 때마다 한글 폰트가 바뀜

**증상.** 한글이 손글씨체나 장식용 서체 같은 엉뚱한 폰트로 나오고, 재시작하면
또 *다른* 폰트로 바뀝니다.

**원인.** 세 가지가 겹칩니다.

1. 새로 만든 보틀의 `drive_c/windows/Fonts` 는 **비어 있습니다.** 모든 글자는
   Wine 을 거쳐 macOS 에서 빌려옵니다.
2. Wine 은 `~/Library/Fonts` 안의 폰트를 **전부** 등록합니다. 장식용 폰트가
   수백 개 깔려 있으면 CJK 요청이 아무 데나 걸릴 수 있고, 어느 것이 뽑히는지는
   폰트 캐시 순서에 달려 있습니다. 그래서 실행할 때마다 달라집니다.
3. Wine 의 대체 폰트 목록은 특정 Windows 폰트 이름을 순서대로 찾습니다.

   ```
   "Tahoma" = GULIM.TTC,Gulim -> MSGOTHIC.TTC,MS UI Gothic
              -> MINGLIU.TTC,PMingLiU -> SIMSUN.TTC,SimSun
              -> MALGUN.TTF,Malgun Gothic -> ...
   ```

   한국어는 **Gulim 이 맨 앞**이라, Malgun Gothic 만 넣어봐야 소용이 없습니다.
   게다가 CrossOver 에는 `[Software\Wine\Fonts\Replacements] "Gulim"="NanumGothic"`
   이 들어 있어서, 요청이 다시 맥 폰트 더미로 돌아가 버립니다.

**해결.** Wine 은 파일 이름이 아니라 파일 *안에* 적힌 폰트 이름으로 찾습니다.
그래서 `NotoSansKR-Regular.otf` 를 `malgun.ttf` 로 복사해봐야 아무 소용이
없습니다. `install.sh` 는 폰트의 `name` 테이블(ID 1/2/4/6 을 고치고 16/17 을 제거)
을 다시 써서 그 파일이 진짜로 `Gulim` 이 되게 만든 뒤 보틀에 설치하고,
`Windows\CurrentVersion\Fonts` 와 `Windows NT\CurrentVersion\Fonts`
**양쪽 모두**에 등록하고, Replacements 항목을 지웁니다.

시스템에 `Gulim` 이라는 이름을 가진 다른 폰트가 없으니 경쟁이 없고, 결과가
항상 같습니다. 폰트 캐시를 지우는 작업은 필요 없었습니다.

---

## Esc 를 눌러도 10초쯤 지나야 멈춤

**증상.** 화면은 바로 멈추는데 음악이 몇 초 동안 계속 나오다가 일시정지 메뉴가
뜹니다.

**원인.** 스킨의 `pause-loop.ogg` 가 지나치게 길기 때문입니다. osu! 는 일시정지
시점에 이 파일을 통째로 메모리에 풀어놓는데, 그 비용은 비트레이트가 아니라
**길이**에 비례합니다. 어떤 스킨은 178초짜리(3.4 MB) 루프를 넣어두었는데, 압축을
풀면 30 MB 가 넘고 Wine 위에서는 몇 초가 걸립니다.

**해결.** 잘라냅니다. 루프용으로는 20초면 충분합니다.

```sh
ffmpeg -i pause-loop.ogg -t 20 -af "afade=t=out:st=18.4:d=1.6" \
       -c:a libvorbis -q:a 5 out.ogg
```

결과 화면의 `applause.ogg` 도 같은 문제를 일으킵니다.

---

## Esc 를 안 눌렀는데 게임이 저절로 멈춤

**증상.** 플레이 도중 갑자기 일시정지됩니다. osu! 설정에서 마우스 버튼과 휠을
막아도 소용이 없습니다.

**원인 (가능성이 높은 순서).**

1. **키보드 리매퍼가 키 입력을 주입하는 경우.** 이 문서를 쓴 환경에서는
   [Karabiner-Elements][k] 의 어떤 규칙이 `CGEventPost` 로 **Shift+Esc** 를 보내고
   있었습니다. `CGEventPost` 는 입력 스트림 최하단에 직접 꽂히기 때문에 Wine 은
   진짜 키 입력과 구분하지 못하고, osu! 의 입력 설정으로는 막을 수 없습니다.

   해결: 문제가 되는 규칙에 조건을 붙여 게임에서는 동작하지 않게 합니다. osu! 의
   화면 프로세스는 `wineloader` 이고 번들 식별자가 없으므로 `file_paths` 로
   맞춥니다.

   ```json
   {
     "type": "frontmost_application_unless",
     "file_paths": ["wineloader"],
     "bundle_identifiers": ["^com\\.codeweavers\\.CrossOver$"]
   }
   ```

2. **창이 뒤로 밀리는 경우.** osu!stable 은 창이 배경으로 가면 무조건 일시정지
   합니다. 창 모드에서 `ConfineMouse = Fullscreen` 이면 커서가 창 밖으로 나갈 수
   있고, 바깥을 한 번 클릭하면 그대로 멈춥니다. 알림 배너도 같은 일을 일으킬 수
   있으니 방해금지 모드를 켜두세요.

[k]: https://karabiner-elements.pqrs.org/

---

## 스킨이 잘리거나 어긋남

**증상.** 16:10 화면(맥북은 대부분 2880×1864)에서 곡 선택이나 결과 화면 우측
하단의 캐릭터 그림이 잘리고, 등급이 틀 밖으로 나갑니다.

**원인.** 대부분의 스킨은 16:9 기준으로 그려집니다. osu!stable 은 UI 를 *세로*
기준으로 확대하기 때문에, 가로는 같고 세로만 긴 화면에서는 모든 것이 약 15 % 커지고
화면 전체 폭을 쓰는 스킨 이미지의 오른쪽이 밖으로 밀려납니다.

```
selection-mode.png = 가로 1371 px
16:9  1920x1080 -> 배율 1.406 -> 1928 px  (화면 폭 1920 — 들어감)
16:10 1920x1243 -> 배율 1.618 -> 2219 px  (299 px 화면 밖)
```

**해결 (권장 순서).**

1. 레터박싱을 켜고 16:9 해상도를 고릅니다. 2880×1864 기준으로 위아래에 약 122 px
   검은 띠가 생기지만, 스킨은 제작자가 의도한 그대로 나옵니다.
2. 문제가 되는 PNG 의 오른쪽 투명 여백만 잘라냅니다. 이미지 전체를 축소하지
   **마세요.** 스킨만 작아지고 osu! 가 직접 그리는 UI 는 그대로라, 이음새가
   어긋납니다.

osu! 의 해상도 목록에는 화면이 실제로 보고하는 모드만 나오므로, 16:10 패널에서는
1920×1080 이 아예 뜨지 않습니다. 게임을 끈 상태에서 설정 파일에 직접 적으세요.

```
WidthFullscreen = 1920
HeightFullscreen = 1080
Letterboxing = 1
```

---

## osu! 를 끌 때마다 설정이 되돌아감

**원인.** osu! 는 종료할 때 메모리에 들고 있던 내용으로 `osu!.<사용자>.cfg` 를
통째로 덮어씁니다.

**해결.** 파일을 고치기 전에 항상 게임을 먼저 종료하세요. 실행 중에 고친 내용은
전부 사라집니다.

---

## 비트맵이 unranked 로 표시됨

**원인.** 폴더를 `Songs/` 에 그냥 복사하면 정식 가져오기 과정을 건너뛰게 되어,
온라인 ID 가 `osu!.db` 에 들어가지 않습니다.

**해결.** 곡 선택 화면에서 <kbd>F5</kbd> 를 눌러 다시 스캔하세요. osu! 가 `.osu`
파일 안의 `BeatmapID`/`BeatmapSetID` 를 읽어 대부분 복구합니다. 그래도 안 되는
것은 `.osz` 를 다시 받아 열면 정상적으로 등록됩니다. 설치 시 만들어진 `.app` 이
`.osz` 를 여는 앱으로 등록되어 있습니다.

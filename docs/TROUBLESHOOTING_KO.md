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

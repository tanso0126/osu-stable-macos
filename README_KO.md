# osu!stable on macOS

[English](README.md) · **한국어** · [中文](README_ZH.md) · [日本語](README_JA.md)

CrossOver 를 이용해 맥에 **osu!stable** 을 설치합니다.

한국어·일본어·중국어 곡 제목이 깨지지 않고 제대로 나오며, `.osz` 비트맵 파일을
더블클릭하면 바로 열립니다.

macOS 26 (Apple Silicon) + CrossOver 25.0.1 에서 테스트했습니다.

## 필요한 것

- macOS 11 이상
- **[CrossOver](https://www.codeweavers.com/crossover)** — 유료 앱, 14일 무료 체험 가능

## 설치

```sh
git clone https://github.com/tanso0126/osu-stable-macos
cd osu-stable-macos
./install.sh
```

20~30분 걸립니다. 대부분 다운로드 시간이니 그냥 켜두면 됩니다.

끝나면 Launchpad 나 Spotlight 에서 **osu!stable** 을 실행하세요.

## 옵션

대부분은 쓸 일 없습니다.

```
./install.sh --lang ko      # 곡 제목 언어: ko, ja, zh, none 중 하나
                            # (기본값은 맥 언어 설정을 따라감)
./install.sh --no-fonts     # 폰트 설정 건너뛰기
./install.sh --no-app       # 앱 아이콘 만들지 않기
./install.sh -y             # 아무것도 묻지 않고 설치
```

중간에 실패해도 다시 실행하면 됩니다. 하던 데서 이어서 진행합니다.

## 잘 안 되면

**[docs/TROUBLESHOOTING_KO.md](docs/TROUBLESHOOTING_KO.md)** 를 보세요.

## 알아둘 것

- 맥에서 그대로 돌아가는 osu!lazer 보다 입력 지연이 조금 있습니다. 실력을 겨루는
  플레이라면 lazer 가 낫고, stable 은 lazer 가 다 표현하지 못하는 스킨을 쓰고
  싶을 때 쓰는 쪽입니다.
- 설정 파일을 직접 고칠 때는 osu! 를 먼저 종료하세요. 게임이 종료할 때 파일을
  덮어씁니다.

## 라이선스

MIT. [LICENSE](LICENSE) 참고.

osu! 는 © ppy Pty Ltd, CrossOver 는 © CodeWeavers 의 저작물이며, 이 프로젝트는
양쪽 모두와 관련이 없습니다.

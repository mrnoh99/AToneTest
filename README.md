# AToneTest

듣고 맞히는 귀 훈련 앱 (iPhone · iPad, iOS 17 이상). 예/아니오 문제로 시작해 단일음, 음정, 화음으로 올라가는 18단계 테스트입니다.

## 빌드

Xcode 16 이상이 필요합니다. 외부 패키지는 없습니다.

```
git clone https://github.com/mrnoh99/AToneTest.git
open AToneTest/AToneTest.xcodeproj
```

- 시뮬레이터: 기기를 고르고 Run(⌘R).
- 실제 iPhone·iPad: **Signing & Capabilities → Team** 에서 본인 Apple 계정을 한 번 고른 뒤 Run.

## 단계

| 단계 | 내용 | 보기 |
|---|---|---|
| 1 | 예/아니오: 들린 음이 화면의 이름(도 · 미 · 솔)과 같은가 | 2 |
| 2 | 예/아니오: 도에서 시까지 일곱 음의 이름이 맞는가 | 2 |
| 3 | 예/아니오: 장음계에 있는 음인가, ♯ · ♭ 음인가 | 2 |
| 4 | 예/아니오: 파♯, 시♭ 같은 ♯ · ♭ 이름이 맞는가 | 2 |
| 5 | 예/아니오: 음계가 틀린 음 없이 올라갔는가 | 2 |
| 6 | 단일음: 도 · 미 · 솔 | 3 |
| 7 | 단일음: 도 레 미 파 솔 | 5 |
| 8 | 단일음: 도에서 시까지 | 7 |
| 9 | 단일음: 세 옥타브에 걸친 일곱 음 | 7 |
| 10 | 단일음: 원래 음에서 ♭ · 제자리 · ♯ 가운데 무엇이 됐는가 | 3 |
| 11 | 단일음: 반음까지 12음 | 12 |
| 12 | 음정: 장3도, 완전5도, 옥타브 | 3 |
| 13 | 음정: 온음계 음정 | 7 |
| 14 | 음정: 단2도부터 옥타브까지 | 12 |
| 15 | 화음: 장화음과 단화음 | 2 |
| 16 | 화음: 장, 단, 감, 증 | 4 |
| 17 | 화음: 조성 안의 I ii iii IV V vi | 6 |
| 18 | 화음: 7화음 | 5 |

처음부터 어느 단계든 골라서 할 수 있습니다. 한 단계는 10문제이고 8개 이상 맞히면 통과로 표시됩니다.

## 방식

- **연습**: 레코드판을 눌러 소리를 익힙니다.
- **듣기**: 소리가 난 뒤 잠시 후 답이 나오는 것을 계속 반복합니다.
- **테스트**: 듣고 고릅니다. 틀리면 정답을 다시 들려주고, 다른 보기를 눌러 비교할 수 있습니다.

예/아니오, 단일음, 17단계는 기준 화음(I–IV–V–I)을 먼저 들려주며, 오른쪽 위에서 조성을 바꿀 수 있습니다. 계이름은 **이동도**(으뜸음이 도)입니다.

## 소리

오른쪽 위 메뉴에서 소리를 고릅니다. 문제를 푸는 도중에 바꾸면 같은 문제를 새 소리로 다시 들려줍니다.

| 소리 | 음원 | 라이선스 |
|---|---|---|
| 피아노 | [Salamander Grand Piano V3](https://archive.org/details/SalamanderGrandPianoV3), Alexander Holm | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| 바이올린 (G3 아래는 첼로) | [VSCO 2 Community Edition](https://github.com/sgossner/VSCO-2-CE) | CC0 |
| 클라리넷 (D3 아래는 바순) | [VSCO 2 Community Edition](https://github.com/sgossner/VSCO-2-CE) | CC0 |
| 파이프 오르간 | [VCSL](https://github.com/sgossner/VCSL) | CC0 |
| 하프 | [VSCO 2 Community Edition](https://github.com/sgossner/VSCO-2-CE) | CC0 |
| 기계음 | 앱이 계산해서 만듦 | |

앱이 쓰는 음역은 G2–F6 입니다. 녹음은 한 채널, 3초로 줄이고 평균율(A4 = 440Hz)에 맞게 음높이와 크기를 고쳤습니다 (`scripts/make-samples.py`).

---

Developed by JaiSung NOH MD 2026

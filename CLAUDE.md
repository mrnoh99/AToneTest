# AToneTest 작업 규칙

- 앱에 영향을 주는 변경을 커밋할 때마다 `scripts/bump-build.sh` 로 빌드 번호를 1 올려 같은 커밋에 넣는다 (문서만 바꾸면 제외).
- 항상 clone 해서 바로 빌드되는 상태로 올리고, 푸시 후 GitHub Actions `iOS Build`(빌드, 단위 테스트, 스크린샷)가 성공하는지 확인한다.
- 외부 패키지를 넣지 않는다.
- 악기 소리(`AToneTest/Audio/Samples/*.flac`)는 `scripts/make-samples.py` 로만 만든다. 악기를 더할 때는 라이선스와 음역(MIDI 43–89)을 먼저 확인한다.
- 피아노는 Salamander Grand Piano(CC BY 3.0)이므로 첫 화면과 README 의 출처 표시를 지우지 않는다.
- 사용자 안내와 문서는 한국어로 쓴다.
- 단계 추가·변경은 `AToneTest/Music/Level.swift` 의 `Level.all` 에서 한다.

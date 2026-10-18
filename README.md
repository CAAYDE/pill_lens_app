# pill_lens_app
android &amp; ios

알약렌즈(Pill Lens) Flutter 앱. 약통 한 칸을 사진 한 장으로 찍어 알약을 각각 식별하고, 식별된 조합의 DUR 공고를 식약처 원문 그대로 보여준다. 연구용 프로토타입.

## 개발 환경

| 항목 | 값 |
|---|---|
| Flutter / Dart | 3.47.7 / 3.13.5 (`flutter upgrade` 금지) |
| JDK | 17 (`flutter config --jdk-dir`로 지정) |
| Android | minSdk 24, compile/targetSdk 36 |
| 패키지명 / 번들 ID | `com.byebyebandman.pilllens` |

## 실행

1. Tailscale 로그인 (개발 서버 `100.93.96.87:8080` 접속용)
2. `env.example.json`을 복사해 `env/dev.json`을 만들고 키를 채운다. 키 값은 팀원에게 1:1로 받는다. `env/`는 git에 올라가지 않는다.
3. 패키지 설치 후 실행
   ```bash
   flutter pub get
   flutter run --dart-define-from-file=env/dev.json
   ```
   VS Code에서는 실행 구성 `dev`(F5)로 같은 효과.

`env/dev.json`을 바꾸면 Android 매니페스트 값이 바뀌므로 핫 리로드가 아니라 다시 빌드해야 한다.

## 주의

- 키·키스토어·`env/dev.json`은 절대 커밋하지 않는다.
- 카카오·구글 로그인은 PC마다 다른 debug keystore 지문을 콘솔에 등록해야 동작한다. 새 PC에서 빌드하면 SHA-1과 카카오 키 해시를 담당자에게 보낼 것.
- `main` 직접 push 금지. 브랜치 → PR → 리뷰 후 머지.

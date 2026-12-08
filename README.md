# dubu

클립보드에 복사한 YouTube 음악 모음 영상 링크를 Spotify 플레이리스트로 바꾸는 모바일 앱. Flutter + Dart, Riverpod, GoRouter, Dio를 사용한다. 곡 목록 추출, 음원 인식, Spotify 매칭과 플레이리스트 생성은 백엔드가 담당한다. [백엔드 저장소](https://github.com/gbsw-dubu/backend) · [아키텍처](docs/architecture.md)

## 실행

```sh
flutter pub get
flutter run --dart-define=API_BASE_URL=https://api.choies.kr/
```

- `API_BASE_URL`에는 앱이 호출할 서버 주소를 넣는다. 외부 API 키와 Spotify 인증값은 백엔드 환경에서 관리한다. [앱 환경 설정](lib/core/config/app_config.dart)
- 같은 Mac에서 실행하는 iOS 시뮬레이터는 로컬 서버에 `127.0.0.1`로 접근할 수 있다. Android 기본 에뮬레이터에서는 `10.0.2.2`를 사용하고, 실기기에서는 기기가 접근할 수 있는 서버 주소를 사용한다. Android 디버그 빌드는 로컬 테스트용 HTTP 요청을 허용한다. [Android 디버그 매니페스트](android/app/src/debug/AndroidManifest.xml)

| 명령 | 하는 일 |
| --- | --- |
| `flutter analyze` | Dart·Flutter 정적 분석 |
| `flutter test --exclude-tags backend` | API 응답 파싱, 화면 전환, 접근성 설정과 화면 크기별 동작 검사 |
| `flutter test test/backend_live_test.dart` | 로컬 서버에서 작업 생성, 상태 조회, 결과 응답 검사 |

## 빌드

```sh
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=https://api.choies.kr/
flutter build ios --release --dart-define=API_BASE_URL=https://api.choies.kr/
```

Android APK는 `build/app/outputs/flutter-apk/`에 생성된다. 현재 Android 릴리스 설정은 테스트용 디버그 키를 사용한다. iPhone 실기기 빌드에는 Xcode 개발 팀과 유효한 서명이 필요하다. [Android 빌드 설정](android/app/build.gradle.kts) · [iOS 프로젝트 설정](ios/Runner.xcodeproj/project.pbxproj)

## 구조

```text
lib/
├── main.dart                              앱 진입점, Riverpod ProviderScope
├── app/
│   ├── app.dart                            MaterialApp 설정
│   ├── router/app_router.dart              GoRouter 화면 경로와 전환
│   └── theme/app_theme.dart                공통 색상과 글꼴 스타일
├── core/
│   ├── config/app_config.dart              API_BASE_URL 읽기와 검증
│   ├── network/dio_client.dart             변환 API의 공통 Dio 설정
│   └── utils/youtube_link.dart             YouTube 영상 링크 검증
├── features/
│   ├── home/screens/home_screen.dart       클립보드 읽기, 마스코트, 변환 시작
│   └── playlist/
│       ├── models/                         작업 상태와 화면에 표시할 결과 데이터
│       ├── providers/                      oEmbed 조회, 작업 생성과 상태 조회
│       ├── screens/                        확인, 진행, 결과 화면
│       ├── services/                       변환 API 호출과 JSON 파싱
│       └── widgets/playlist_cover.dart      두 화면에서 쓰는 대표 표지
└── shared/widgets/                         반응형 레이아웃과 공통 UI
```

## 처리 흐름

```text
클립보드 → 홈 → 플레이리스트 확인 → 변환 진행 → 결과 → Spotify
                                      └─ 실패 안내 → 홈
```

1. **홈**에서 클립보드의 영상 URL을 검증한다. 유효한 YouTube 링크가 새로 감지되면 YouTube 캐릭터 모션을 한 번 재생한다. 링크가 비어 있거나 유효하지 않으면 변환 버튼 아래에 안내를 3초간 표시한다. [홈 화면](lib/features/home/screens/home_screen.dart)
2. **확인 화면**에서 YouTube oEmbed로 제목과 썸네일을 조회한다. 미리보기 조회가 실패해도 복사한 링크를 확인하고 변환을 시작할 수 있다. [미리보기 조회](lib/features/playlist/providers/youtube_video_preview_provider.dart) · [확인 화면](lib/features/playlist/screens/playlist_confirmation_screen.dart)
3. **진행 화면**에서 `POST /api/v1/conversions`에 `youtubeUrl`을 보내고, 반환된 작업 ID로 `GET /api/v1/conversions/{id}`를 반복 호출한다. 진행률이 없거나 0%이면 파란 막대가 움직이고, 양수 진행률을 받으면 그만큼 채운다. `FAILED` 또는 요청 오류는 화면 안에 표시한다. 서버가 `mock: true`로 표시한 작업도 여기서 안내한다. [변환 서비스](lib/features/playlist/services/playlist_conversion_service.dart) · [변환 상태 관리](lib/features/playlist/providers/playlist_conversion_result_provider.dart) · [진행 화면](lib/features/playlist/screens/playlist_progress_screen.dart)
4. **결과 화면**은 `COMPLETED`에서 열리며 제목, 곡 수, 곡 목록과 Spotify 버튼을 표시한다. 상단 표지는 YouTube 썸네일이며 확인 화면과 같은 위젯에서 원본 구도와 흐린 배경을 표시한다. Spotify 버튼은 앱으로 열기를 시도한 뒤 브라우저를 사용한다. [결과 화면](lib/features/playlist/screens/playlist_result_screen.dart) · [공통 표지 위젯](lib/features/playlist/widgets/playlist_cover.dart)

## 코드 리뷰

| 항목 | 현재 동작과 개선할 부분 |
| --- | --- |
| 변환 상태 조회 | 각 HTTP 요청에는 타임아웃이 있지만 작업 전체에는 제한 시간이 없다. 서버가 진행 중 상태를 계속 보내면 화면이 기다리고, 앱이 모르는 상태를 받으면 조회가 멈춰도 준비 문구가 남을 수 있다. 전체 제한 시간과 알 수 없는 상태의 오류 표시를 추가한다. [변환 상태 관리](lib/features/playlist/providers/playlist_conversion_result_provider.dart) · [진행 화면](lib/features/playlist/screens/playlist_progress_screen.dart) |
| 결과 곡 수 | 화면은 표시할 목록의 길이를 사용한다. 응답에 Spotify 매칭 정보가 한 곡도 없으면 후보곡을 표시하는 분기가 있어, 표시된 곡 수가 실제 Spotify 재생목록과 다를 수 있다. 후보곡과 추가된 곡의 표시 기준을 정한다. [결과 데이터 변환](lib/features/playlist/models/conversion_job.dart) |
| 연동 테스트 | 로컬 API 테스트는 서버가 꺼져 있으면 테스트 본문을 건너뛰고도 성공으로 집계될 수 있다. 실기기 통합 테스트는 현재 버튼 문구와 다른 문구, 모의 백엔드의 고정 결과를 기대한다. 미실행 상태를 명시하고 현재 화면 문구와 서버 응답에 맞춰 테스트를 갱신한다. [로컬 API 테스트](test/backend_live_test.dart) · [실기기 통합 테스트](integration_test/playlist_flow_test.dart) |
| Android 배포 | 현재 패키지 ID는 `com.example.dubu`이고 릴리스 빌드도 디버그 키로 서명한다. 공개 배포 전에 패키지 ID와 릴리스 서명을 확정한다. [Android 빌드 설정](android/app/build.gradle.kts) |

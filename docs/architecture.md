# dubu 프로젝트와 아키텍처

dubu는 클립보드에 복사된 유튜브 음악 모음 영상 URL을 입력으로 받아 Spotify 플레이리스트 결과를 보여 주는 Flutter·Dart 앱이다. Android를 우선 배포한다. 개발 일정은 1일차 기능 구현, 2일차 QA 및 안정화, 3일차 빌드 및 배포다.

- [GitHub 저장소](https://github.com/gbsw-dubu/app)
- [Figma 디자인](https://www.figma.com/design/JBfpYQZVt42QAOKoqHWu0Y/Untitled?node-id=0-1&t=6weE20drHe3xnFe4-1)
- [백엔드 API 명세서](https://claude.ai/artifact/GPcDboXDE7ABme1KJGUSit#37c75b6e-c4a1). v0.1 초안.

## 개발 환경

초기 설정 검증 환경은 Flutter 3.41.6과 Dart 3.11.4다. Android의 최소 SDK는 Flutter 설정을 따르며 이 환경에서는 API 24다.

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

초기 화면은 API Base URL 없이 시작된다. 연동할 때 백엔드가 제공한 주소를 `flutter run --dart-define='API_BASE_URL=<base-url>'`의 `<base-url>` 자리에 전달한다. `--dart-define` 값은 빌드에 포함되므로 공개 가능한 환경값만 넣는다.

## 디렉터리

```text
lib/
├── main.dart
├── app/
│   ├── app.dart
│   ├── router/app_router.dart
│   └── theme/app_theme.dart
├── core/
│   ├── config/app_config.dart
│   ├── network/dio_client.dart
│   └── utils/youtube_link.dart
└── features/
    ├── home/screens/home_screen.dart
    └── playlist/
        ├── models/playlist_conversion_result.dart
        ├── providers/
        │   ├── playlist_conversion_result_provider.dart
        │   └── youtube_video_preview_provider.dart
        └── screens/
            ├── playlist_confirmation_screen.dart
            ├── playlist_progress_screen.dart
            └── playlist_result_screen.dart
assets/                  기존 HTML 마스코트 시안 3개
test/                    시작·라우팅 및 Dio 설정 검사
docs/                    프로젝트 및 아키텍처 문서
```

`main.dart`에서 Riverpod의 `ProviderScope`를 설치한다. `app/`은 앱 조립, 인증과 무관한 화면 경로, 테마를 담당한다. 테마는 Flutter Material 3 기본값으로 시작하고 디자인 적용 시 같은 위치에 색상과 타이포그래피를 추가한다. `core/`에는 기능에 공통인 환경 설정과 Dio 인스턴스를 둔다. Dio는 실제로 필요할 때 구성되며, URL이 없거나 형식이 잘못되면 설정 오류를 반환한다. 서비스는 요청 경로를 Base URL 기준의 상대 경로로 전달한다.

홈은 클립보드 접근과 YouTube URL 검증을 담당한다. 확인·진행·결과는 같은 변환 작업의 데이터를 공유하므로 하나의 `playlist` feature로 유지한다. 백엔드 연동 단계에서 그 기능 안에 모델, Dio를 사용하는 서비스, 변환 상태와 작업 수명주기를 관리하는 Riverpod provider를 추가한다. 테스트에서는 provider를 재정의해 응답을 대체할 수 있다.

## 화면과 연동 계획

| 경로 | 기능 구현 시 표시할 내용 |
| --- | --- |
| `/` | 마스코트, Spotify 변환 버튼, 클립보드 URL 확인 |
| `/playlist/confirm` | 복사한 링크, 영상 제목·썸네일 표시 영역, 확인·취소 버튼 |
| `/playlist/progress` | 마스코트, 진행률과 상태 문구 |
| `/playlist/result` | 커버, 제목, 곡·가수 목록, Spotify 열기 |

변환 버튼을 누르면 홈 화면이 현재 클립보드의 YouTube URL을 검증한다. 유효한 링크가 있으면 확인 화면으로 이동하고, 링크가 없거나 유효하지 않으면 버튼 바로 아래에 안내 문구를 표시한다. 확인 화면의 취소 버튼은 홈으로 돌아가고, 확인 버튼은 같은 URL을 가지고 진행 경로로 이동한다. 진행 화면은 서버 연동 전까지 대기 상태와 진행률 막대를 표시한다. 진행 화면에서 완료 데이터를 받으면 결과 경로로 이동한다. 결과 화면은 표지, 제목, 곡 목록 및 Spotify 링크를 표시하며 뒤로가기는 메인 화면으로 돌아간다. 서버 연동 전에는 디버그 빌드의 결과 화면 테스트 버튼으로 예시 데이터를 확인할 수 있다. 실제 연동 시 작업 상태가 없는 접근 처리, 중복 요청 방지, 취소 및 재시도 동작을 추가한다.

확인 화면은 YouTube oEmbed를 직접 호출해 원본 영상 제목과 썸네일을 표시한다. 요청에는 영상 ID만 담은 표준 YouTube 주소를 사용한다. 조회 실패 시 기본 표지와 복사한 링크를 표시하고 확인·취소는 계속 사용할 수 있다. 변환 데이터는 백엔드에 요청한다. 백엔드는 영상·댓글 분석, 곡 순서 추출, Spotify 매칭·플레이리스트 생성과 진행 상태 반환을 담당한다.

기존 HTML은 마스코트 원본으로 유지한다. 홈은 `dubu-idle.html`의 Canvas를 변환한 `assets/home/dubu_idle.webp`를 재생하고, 동작 줄이기 설정에서는 정지 프레임을 표시한다. 홈에 진입하거나 복귀했을 때 새 YouTube 영상 링크가 감지되면 `dubu-youtube.html`의 Canvas를 변환한 4.4초 모션을 한 번 재생하고 대기 모션으로 돌아온다. 두 플랫폼 모두 같은 YouTube 링크 검증 함수를 사용한다. iOS 14 이상은 클립보드에서 URL 패턴을 확인한 뒤 시스템이 허용한 주소만 검증한다. 클립보드가 바뀔 때까지 조회 결과를 재사용한다. 버튼의 Spotify 마크는 Figma 원본 벡터를 PNG로 변환해 사용한다. 진행 화면은 `dubu-youtube:spotify.html`의 Canvas를 변환한 4.4초 WebP 모션을 반복하고, 동작 줄이기 설정에서는 같은 모션의 정지 프레임을 표시한다. `dubu-youtube:spotify.html`의 콜론은 Windows 체크아웃에 걸릴 수 있다.

## Android 배포 전 확인

- 메인 매니페스트의 `android.permission.INTERNET`으로 릴리스 빌드에서도 YouTube 미리보기를 조회한다.
- 패키지 ID는 현재 `com.example.dubu`이고 release 빌드는 debug 서명 설정을 사용한다. 배포 전에 패키지 ID와 릴리스 서명을 확정한다.

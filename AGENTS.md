# dubu 개발 지침

dubu는 유튜브 음악 모음 영상 URL을 Spotify 플레이리스트로 변환하는 Flutter 앱이다. 우선 배포 플랫폼은 Android이며 이 저장소는 Flutter 프론트엔드를 관리한다. 프로젝트 구조와 실행 방법은 [아키텍처 문서](docs/architecture.md)를 참고한다.

## 사용자 흐름

- 메인 화면은 상부의 마스코트와 변환 버튼으로 구성한다. 변환 버튼을 누를 때 Flutter Clipboard API로 읽는다. 유효한 YouTube 영상 URL이면 확인 화면으로 이동하고, URL이 없거나 유효하지 않으면 버튼 아래에 안내 문구를 표시한다. 복사된 YouTube 영상 링크가 있는 상태로 홈에 돌아오면 YouTube 모션을 한 번 보여 준다. iOS에서는 시스템이 붙여넣기를 허용한 경우 링크를 확인한다.
- 확인 화면은 YouTube oEmbed에서 조회한 원본 영상 제목과 썸네일을 미리보기로 보여 준다. 사용자가 확인한 뒤 변환을 시작한다.
- 진행 화면은 마스코트, 진행률 게이지, 상태 문구를 보여 준다. 변환 완료 시 결과 화면으로 이동한다.
- 결과 화면은 커버, 제목, 곡 목록, 가수, Spotify 열기 버튼을 제공한다. 뒤로가기는 메인 화면으로 돌아간다.
- 회원가입, 로그인, URL 입력창, 하단 내비게이션, 마이페이지, 변환 기록은 현재 범위에서 제외한다.

## 구현 규칙

- `lib/features/home`에 클립보드 접근과 입력 흐름을 두고, 확인·진행·결과의 상태와 기능은 `lib/features/playlist`에서 함께 관리한다.
- 화면에서 직접 HTTP 요청을 하지 않는다. 화면은 Riverpod으로 상태를 구독하고, 변환 상태는 playlist provider에서, 백엔드 통신은 playlist service에서 관리한다. 공통 클라이언트는 Dio를 사용한다.
- YouTube 영상·댓글 분석, 곡 순서 추출, Spotify 매칭과 플레이리스트 생성은 백엔드가 담당한다. Flutter는 확인 화면의 YouTube oEmbed 미리보기만 직접 조회한다. Flutter에서 YouTube Data API 또는 Spotify API를 호출하지 않는다. 결과 링크 실행은 `url_launcher`를 사용한다.
- 백엔드 명세에서 확인한 엔드포인트, 인증 방식, 응답 필드와 상태 값만 구현한다. 개발 중 테스트에는 provider override 또는 가짜 응답을 사용한다.
- API Base URL은 `API_BASE_URL`로 전달한다. API Key, Secret, Token 등 민감한 값은 소스, Git 및 앱 빌드 설정에 저장하지 않는다.
- 앱에서 표시하는 오류와 안내는 관련 요소 옆이나 화면의 여백에 텍스트로 표시하고, 문구가 나타나도 기존 요소의 위치와 크기를 유지한다. 동작 결과 안내는 3초 동안 표시한다. 화면은 안전 영역과 가용 공간을 기준으로 배치하고, 화면이 작거나 글자가 크면 스크롤로 모든 동작에 접근할 수 있게 한다.
- 화면 이동은 GoRouter, 전역 색상과 타이포그래피는 `lib/app/theme/`에서 관리한다. 여러 화면에서 사용하는 UI만 공통 위젯으로 추출한다.
- Dart 파일은 `snake_case`, 클래스는 `PascalCase`로 작성한다. 필요한 파일과 패키지만 추가하고, 설치 전 Flutter·Dart SDK 호환성을 확인한다.
- 기존 Android 설정과 Git 연결을 유지한다. 네이티브 Kotlin 추가와 commit·push는 요청 범위에 포함될 때 진행한다.
- 변경 후 `flutter analyze`와 `flutter test`를 실행한다.

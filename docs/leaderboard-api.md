# dubu 리더보드 API 명세서

2026.12.09 · v0.1 초안 · 프론트엔드·백엔드 합의용

YouTube 플레이리스트 영상을 Spotify로 변환해 달라는 요청 횟수 순으로 보여준다. 순위에서 원하는 영상을 누르면 해당 영상의 Spotify 변환을 시작한다. 조회와 집계는 로그인 없이 이용한다. 화면에는 **변환 요청 N회**로 표시한다. 순위 항목은 기존 변환 API가 지원하는 단일 YouTube 음악 모음 영상이다.

## 공통 규칙

| 항목 | 규칙 |
| --- | --- |
| 개발 API 기준 주소 | `http://localhost:3000/api/v1` |
| 배포 API 기준 주소 | `https://api.choies.kr/api/v1` |
| 데이터 형식 | UTF-8 JSON, camelCase |
| 시간 | ISO 8601 UTC |
| 인증 | 없음 |
| 집계 기간 | 집계 기능 활성화 이후 누적 |
| 집계 단위 | 정규화한 YouTube `videoId` 한 개당 순위 항목 하나 |

## 엔드포인트

| 메서드와 경로 | 역할 |
| --- | --- |
| `GET /api/v1/leaderboard` | YouTube 플레이리스트 영상 순위 조회 |
| `POST /api/v1/conversions` | 기존 변환 요청. 집계 가능한 요청이면 서버가 1회 기록 |
| `GET /api/v1/conversions/{conversionId}` | POST에서 반환된 작업 ID로 진행 상태와 변환 결과 조회 |

기존 변환 API의 요청과 응답 형식은 유지한다. 순위를 올리기 위한 별도 앱 요청은 필요 없다.

## GET /api/v1/leaderboard

요청 본문 없음. `limit`은 선택 쿼리 파라미터이며 정수 1~50을 허용한다. 기본값은 20이다. v0.1에서는 상위 목록을 한 번에 반환한다.

```http
GET /api/v1/leaderboard?limit=20
Accept: application/json
```

### 200 OK

예시 ID와 제목은 설명용이다.

```json
{
  "items": [
    {
      "rank": 1,
      "requestCount": 42,
      "videoId": "aBcDeFgHiJk",
      "youtubeUrl": "https://www.youtube.com/watch?v=aBcDeFgHiJk",
      "title": "새벽에 듣기 좋은 음악",
      "thumbnailUrl": "https://i.ytimg.com/vi/aBcDeFgHiJk/hqdefault.jpg"
    }
  ]
}
```

| 필드 | 타입 | 의미 |
| --- | --- | --- |
| `items` | array | 순위 목록. 공개할 항목이 없으면 `[]` |
| `rank` | int | 정렬 후 1부터 부여한 표시 순번 |
| `requestCount` | int | 영상의 누적 변환 요청 횟수 |
| `videoId` | string | 11자리 원본 YouTube 영상 ID |
| `youtubeUrl` | string | 변환 POST에 전달할 표준 YouTube 영상 URL |
| `title` | string? | 원본 영상 제목. 아직 가져오지 못했으면 `null` |
| `thumbnailUrl` | string? | 원본 영상 썸네일. 아직 가져오지 못했으면 `null` |

요청 횟수 내림차순으로 정렬한다. 동률이면 마지막 집계 요청 시각이 최신인 영상이 먼저 오고, 그 시각도 같으면 `videoId` 오름차순으로 정렬한다. 동률에도 순번은 차례대로 부여한다.

### 오류 응답

기존 API와 같은 `error.code`, `error.message`, 선택 필드 `error.details` 구조를 쓴다.

| HTTP | 코드 | 조건 |
| --- | --- | --- |
| 400 | `INVALID_REQUEST` | `limit`이 정수가 아니거나 허용 범위를 벗어남 |
| 429 | `RATE_LIMITED` | 조회 제한을 적용한 서버에서 한도 초과. `Retry-After` 헤더 포함 |
| 500 | `INTERNAL_ERROR` | 서버 내부 오류 |

```json
{
  "error": {
    "code": "INVALID_REQUEST",
    "message": "limit은 1 이상 50 이하의 정수여야 합니다.",
    "details": { "field": "limit" }
  }
}
```

## 집계 규칙

| 상황 | 집계 |
| --- | --- |
| 유효한 변환 POST → 신규 작업 또는 처리 중 작업 재사용(`202`) | 요청마다 +1 |
| 유효한 변환 POST → 완료 결과 재사용(`200`, `status: COMPLETED`) | 요청마다 +1 |
| 유효한 변환 POST → 저장된 실패 결과 재사용(`200`, `status: FAILED`) | 요청마다 +1 |
| 잘못된 URL, 요청 제한, 요청 처리 중 서버 오류, 모의 변환 | 제외 |
| 변환 상태 GET, 순위 GET, Spotify 링크 열기 | 제외 |

- 주소 형식이나 시간 파라미터가 달라도 `videoId`가 같으면 같은 카운터를 사용한다. 접수한 `202`는 이후 작업이 실패해도 요청 횟수로 유지한다. 홈과 리더보드에서 시작한 POST에는 같은 기준을 적용한다. 항목을 눌러도 서버에 변환 요청이 접수되어야 횟수가 오른다.
- 서버 DB에서 `videoId`별로 원자적으로 증가시킨다. 같은 HTTP 요청 안에서 작업 생성 경합을 내부적으로 재시도해도 한 번만 기록한다. 별도의 유효한 POST가 두 개 도착하면 2회로 집계되므로, 앱은 요청 중 중복 탭을 막고 네트워크 타임아웃으로 POST를 자동 재전송하지 않는다.
- 기존 `conversions` 행은 같은 영상의 여러 요청을 하나로 묶으므로 행 개수로 과거 요청 횟수를 복원할 수 없다. 신규 카운터는 0에서 시작하며, 기존 영상은 활성화 이후 첫 유효 요청부터 집계할 수 있다.
- 실제 변환 요청이 한 번 이상 집계되면 순위에 포함한다. 작업 대기·처리 중·실패 상태와 Spotify 링크가 없는 영상도 집계 횟수에 따라 표시한다. 조회는 저장된 영상 정보와 집계 값을 사용한다.

## Flutter 연동

1. 리더보드 화면 진입과 새로고침 시 목록을 조회한다. 배열 순서와 `rank`를 그대로 사용한다.
2. `200`에 빈 배열이면 아직 집계된 목록이 없다고 표시한다. 통신 오류는 화면에 안내하고 다시 조회할 수 있게 한다. `429`이면 서버가 알려준 대기 시간을 따른다.
3. 항목을 누르면 `youtubeUrl`을 담아 기존 `POST /api/v1/conversions`를 호출하고 변환 흐름을 시작한다. 제목이 없으면 ‘YouTube 영상’, 표지가 없으면 기본 이미지를 사용한다.
4. POST 응답의 `status`를 확인한다. `COMPLETED`면 기존 결과 화면을 연다. 진행 중이면 반환된 `conversionId`로 기존 상태 API를 조회해 완료를 기다린다. `FAILED`면 기존 실패 안내를 표시한다. Spotify 링크는 완료된 변환 응답에서 받는다.

## 구현 전 합의할 항목

- 누적 상위 20개로 시작할지, 주간 순위도 제공할지
- 한 사람이 여러 번 요청하는 경우의 집계 기준과 리더보드 조회 제한
- 저장된 실패 결과를 다시 받은 유효 요청도 집계하는 기준을 유지할지

## 참고

- [기존 YouTube 플리 → Spotify 변환 API 명세서](https://claude.ai/artifact/GPcDboXDE7ABme1KJGUSit#37c75b6e-c4a1)

# 그때도 그랬개 — Flutter 앱

402×874 기준, Noto Sans KR, 크림색 배경과 세이지 그린으로 구성한 7개 화면입니다.

## 실행

터미널이 홈 폴더에 있으면 먼저 프로젝트 폴더로 이동합니다.

```sh
git clone https://github.com/pongyujin/geuttaedo-geuraetgae.git
cd geuttaedo-geuraetgae
flutter pub get
flutter run -d chrome
```

이미 앱이 실행 중이면 터미널에서 `R`(대문자)을 눌러 다시 시작합니다. 에셋 변경이 반영되지 않으면 `q`로 종료한 후 다시 실행합니다.

## 현재 구현

이메일 회원가입·로그인 → 반려견 등록 → 앨범에서 사진 선택 → 사진과 기록 저장 → 상세 조회·수정·삭제를 지원합니다. 메모만 저장할 수도 있습니다. 앱을 다시 실행하면 로그인 세션과 서버 기록을 복원합니다.

- 회원가입 후 받은 이메일의 인증 링크를 누르고 앱으로 돌아와 로그인하세요.
- 사진: Supabase의 비공개 `record-photos` 버킷. 최대 10MB, JPG/PNG/WebP.
- DB: `pets`, `health_records`. 사진 URL 대신 `사용자ID/기록ID/파일명` 경로를 저장하고, 표시할 때 만료되는 URL을 발급합니다.
- 사용자별 접근은 DB·Storage의 RLS 정책으로 제한합니다. 기본 반려견은 사용자 메타데이터에 저장합니다.
- 업로드 후 기록 저장 실패 시 새 사진 삭제를 시도합니다. 이전 사진 정리 실패 시 안내를 표시합니다.
- AI 특징 분석: 코랩의 Qwen3-VL-8B API에 사진과 로그인 확인용 토큰을 보내고, 네 항목을 사용자가 확인·수정한 후 저장합니다. 분석 없이 기록만 저장할 수도 있습니다. 유사 검색은 Qwen3-VL-Embedding-2B를 사용합니다. 같은 반려견·같은 기록 종류·현재 기록보다 이전 일시·사진이 있는 기록을 대상으로 자기 자신을 제외해 Top 3를 반환합니다.
- 분석 결과 저장 전 `supabase/add_observation.sql`을 Supabase SQL Editor에서 실행하세요.
- 임시 코랩 서버 주소는 재시작 시 변경됩니다. 빌드할 때 `--dart-define=ANALYSIS_SERVER_URL=https://새주소`로 지정할 수 있습니다. 코랩이 종료되면 분석 요청은 실패하지만 기록만 저장은 계속 가능합니다.

`lib/main.dart`에 프로젝트 URL과 공개 publishable key가 기본 설정되어 있습니다. 다른 프로젝트는 `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`로 지정하세요. service_role 키는 앱에 넣지 않습니다.

## 직접 확인할 저장 동작

1. 계정 생성·이메일 인증·로그인 후 반려견 등록.
2. 사진과 메모 저장 후 상세에서 사진 확인.
3. 브라우저 새로고침 또는 앱 재시작 후 같은 기록 확인.
4. 메모 수정·다른 사진으로 교체 후 다시 접속해 확인.
5. 기록 삭제 후 다시 접속해 목록에서 삭제됐는지 확인.
6. 로그아웃·다른 계정 로그인 후 서로의 기록이 보이지 않는지 확인.

자동 테스트는 분석 API 대역을 사용한 사진 전송·JSON 검증·서버 실패 처리와 저장소 대역을 사용한 재로딩·저장/삭제 실패 처리와 화면 이동·화면 크기를 검사합니다. 실제 계정의 인증·업로드·RLS 검증은 위 절차로 별도 확인해야 합니다.

## 디자인 근거

- 기준서: 상위 `sources/` 원본(변경 없음)
- Figma 파일: `VuyAayF3wJjFjrfd7bvuKR`, `02_세부 화면`
- 1번: 사용자 첨부 스크린샷
- 2~7번: 앞서 조회한 Figma 문구·위치·크기 메타데이터와 이번 브라우저 시각 확인
- Figma MCP 호출 한도 때문에 원본의 전체 스타일 수치를 조회하지 못했습니다. 사용자 승인에 따라 공통 스타일로 근사 구현했으며 픽셀 단위 일치 검수는 미완료입니다.
- 원본처럼 카드 폭 342px, 기준 좌우 여백 24/36px을 사용합니다. 넓은 브라우저에서는 화면을 402px로 제한하고 작은 화면에서는 본문 스크롤과 줄바꿈을 허용합니다.

## 코드 구조

- `lib/app.dart`: 화면 경로와 앱 생명주기
- `lib/screens/`: 7개 화면, 화면별 파일
- `lib/components/`: 카드·버튼·헤더·달력·하단 메뉴
- `lib/models/health_record.dart`: 기록·반려견 데이터
- `lib/state/demo_store.dart`: 서버 저장소와 연결되는 화면 상태
- `lib/services/`: Supabase 데이터·사진 저장과 오류 처리
- `lib/screens/auth_gate.dart`: 인증과 첫 반려견 등록
- `lib/theme/app_theme.dart`: 공통 색상·글꼴·입력 스타일

## 확인

```sh
flutter analyze
flutter test
flutter build web --no-web-resources-cdn
```

테스트는 기록 생성 → 관찰값 변경 → 저장 → 상세 수정 → 삭제(취소 포함), 반려견 수정·등록·기록 분리와 7개 화면의 402×874 및 320×640/글꼴 150% 렌더링을 검사합니다.
`preview/screen_1.png` ~ `preview/screen_7.png`는 실제 Flutter 렌더링 결과입니다.

## 포함된 폰트와 이미지

- Noto Sans KR: Google Fonts, SIL OFL. `assets/fonts/OFL.txt`
- 강아지 아이콘: Twemoji, Copyright Twitter, Inc and other contributors, CC BY 4.0. https://github.com/twitter/twemoji
  - 원본 `assets/72x72/1f436.png`를 수정 없이 포함했습니다.
  - 라이선스: `assets/images/LICENSE-GRAPHICS`

## 유사 기록 검색

- 코랩에 임베딩 추가 스크립트를 실행하고 `supabase/add_embedding.sql`을 적용합니다.
- 처음 검색할 때 사진별 2048차원 벡터를 생성해 기록의 `image_embedding`에 저장합니다. 모델·검색 프롬프트·사진 경로가 같은 캐시만 재사용합니다. 사진 변경 시 초기화합니다.
- 사용자 확인 완료된 값만 보정합니다: 붉은 영역 일치 +0.02 / 불일치 -0.02, 색상 일치 +0.01, 거품·고형물 각각 +0.005. 미확인 값은 0입니다.
- 점수는 코사인 + 특징 보정이며 정답 확률이 아닙니다. 현재 하한선은 미적용입니다.
- 먼저 과거 사진 기록을 만들고, 최신 기록 상세의 ‘유사한 과거 기록 보기’를 선택합니다. 서버 오류는 재시도를 안내하며 예시 결과로 대체하지 않습니다.

## 맥 서버 연결 (2026-10-21)

기본 서버는 `http://jeong-yujin-ui-macbookair.local:8766`입니다. 맥과 아이폰을 같은 Wi-Fi에 연결합니다. 맥 로그인 시 서버가 자동 시작되며, 실행 중에는 두 모델을 메모리에서 재사용합니다. 코랩/임시 터널 주소가 필요 없습니다.

반려견 관리 → AI 서버 설정에서 주소를 확인·저장할 수 있습니다. 맥이 꺼져 있거나 잠들었거나 다른 네트워크에 있으면 분석/검색에 연결되지 않으며 기록 저장은 계속 동작합니다.

Apple Silicon용 MLX 4비트 변환본(8B 특징, 2B 임베딩)과 768px 이미지 입력을 사용합니다. 코랩 벡터와 섞지 않도록 검색 모델 ID·처리 프로필을 분리합니다. 첫 검색은 새 벡터를 생성하고 이후 재사용합니다.

실행 데이터·가상환경: `~/Library/Application Support/GeuttaedoAI`. 사용자 자동 시작: `~/Library/LaunchAgents/com.geuttaedo.local-ai.plist`.

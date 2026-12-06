# 그때도 그랬개 — 작업 기록 (2026-12-03까지, 옛 CLAUDE.md 전체)

이 파일은 Claude 앱 대화에서 한 작업을 코드 모드에서 이어가기 위한 정리야.
새 세션은 이 파일과 `design/prototype/` 폴더를 먼저 읽고 시작하면 돼.

## 프로젝트 위치
- 리디자인 Flutter 앱(지금 작업 대상): `~/Developer/geuttaedo_redesign`
  - 테마 `lib/theme/app_theme.dart`, 공용 `lib/components/` (feature_parts, photo_reveal, screen_parts의 `choiceChip()`), 화면 `lib/screens/` (history / detail / analysis / form / similar / hospital_summary), 테스트 `test/redesign_test.dart`, `DESIGN.md`
- 원본 Flutter 앱: `~/.codex/.chatgpt-projects/g-p-6aa94dd4a9c881919b47ebde89a09282/flutter_app` (백업: `~/Developer/flutter_app_lib_backup_before_redesign.tgz`)
- 로컬 AI 서버 소스: `~/Documents/Codex/2026-10-01/chatgpt-conversation-6a9f6841-0be4-83ee-bb4b/local_server`
  - 실행 위치: `~/Library/Application Support/GeuttaedoAI`, 포트 8766, 주소 `http://jeong-yujin-ui-macbookair.local:8766`
  - 모델: 특징 분석 Qwen3-VL-8B (MLX), 유사 검색 Qwen3-VL-Embedding-2B
  - 특징 프롬프트는 **B**로 바꿔 둠 (engine.py / server.py 의 prompt_version 'B')
- 백엔드: Supabase (프로젝트가 일시정지되면 대시보드에서 resume)
- 시드 스크립트: `~/Developer/seed_demo_records.py`

## 이미 끝난 일
- 색 먼저 거르는 유사도 실험 → 앱에 "사용자가 확인한 색으로 먼저 필터" 적용, 노션 실험 페이지 정리
- iOS 빌드: Xcode 업데이트, deployment target 15.0
- 병원 제출용 요약 + PNG 공유(share_plus)
- 리디자인 사본(`geuttaedo_redesign`): 사진은 기본 접힘, 칩 글자 가독성 수정, 5개 화면 리디자인
- 평가 논문용 텍스트와 작품 개요도 PNG

## 이번 대화에서 정한 방향 (교수님 피드백: "구토에만 너무 치우침")
앱을 **반려견 생활 기록 앱 + 안에 AI**로 넓힌다.
- 기록 종류 5개: 건강 이상 / 병원·약 / 먹는 것 / 일상(산책·체중·미용) / 메모
- 병원·약: 방문 이유, 받은 검사(피검사·엑스레이·초음파·소변·기타, 여러 개), 진단·처방 메모, 금액(지출 자동 합산), 접어둔 "결과지 사진 · 다음 방문일 · 처방 약"
- 홈: 오늘 컨디션 한 번 탭(좋음/보통/별로), 다가오는 일정 D-day, 최근 기록, 맨 아래 이번 달 지출
- 찾기 탭: "기록 찾기 도우미" 채팅 — 질문 → 찾은 조건 표시 → **실제 기록만** 답변 + 기록 카드, 진단은 하지 않음
- 유사 기록 결과에 "그 무렵 있었던 일"(사료 변경, 병원 방문 등) 같이 보여주기
- 병원 제출용 요약: **금액 빼기**, 기록 목록 먼저, 그 다음 "평소 생활"(산책 횟수·평균 시간, 컨디션 일수, 체중 변화, 사료 변경), 사진은 **크게** 넣고 기본 켜짐
- AI 분석 / 유사 검색 중에는 **퍼센트 진행 화면** (단계 3개 + 남은 시간). MLX는 진행률을 안 주니 서버가 단계 이벤트를 보내고 앱이 단계 사이를 시간 기준으로 채우는 방식

## 디자인 시스템 (Shifty 커뮤니티 키트 참고)
- 주요색 주황 `#FD6B22` (단계: #FD894E #FEA67A #FEC4A7 #FFE1D3 #FFF1E9) — 주요 버튼, 선택 칩, 달력 선택, 스위치, 강조 링크
- 어두운색 `#1B1D21` — 상단 영역, 하단바 / 글자 기본색
- 보조 글자 `#76777A`, 테두리 `#E8E8E9`, 회색 칸 `#F4F4F4` / `#F7F7F8`, 비활성 `#D9D9D9`
- 성공 `#4EBF67`(초록은 성공 표시에만), 실패·삭제 `#FF3D00`, 주의 `#FF6629`
- 기록 종류 색(아이콘 + 연한 바탕): 건강 이상 `#FF4D4D`/`#FFEDED`, 병원·약 `#3E8CFF`/`#EAF2FF`, 먹는 것 `#BA58FE`/`#F6EAFF`, 일상 `#4EBF67`/`#E9F7EC`, 메모 `#9A9DA3`/`#F4F4F4`
- 글꼴: 영문·숫자 DM Sans, 한글 Noto Sans KR
- 글자 크기: 제목1 32/42 · 제목2 26/34 · 제목3 22/30 · 제목4 18/26 · 제목5 16/24 · 제목6 14/22 (Bold) / 본문1 18/28 · 본문2 15/24 · 본문3 13/20
- 화면 틀: 어두운 상단(가운데 제목, 왼쪽 뒤로/메뉴, 오른쪽 알림) + 위 모서리 32px 둥근 흰 시트
- 하단바: 어두운 바 5칸(홈 · 기록 · 주황 + · 찾기 · 토리). 이름은 모든 칸에 늘 보이고, 지금 탭 자리만 부드러운 곡선으로 솟아 흰 원 + 주황 아이콘
- 입력칸: 이름표가 테두리 위에 걸친 모양, 입력 중 주황 테두리
- 둘 중 하나 고르기(성별·중성화·기간): 회색 바 안에서 고른 칸만 흰 바탕 + 주황 글씨
- 기록 목록: 점 대신 종류별 아이콘(구토=맥박선, 병원=십자, 사료=그릇, 산책=걷는 사람, 컨디션=웃는/찡그린 얼굴, 체중=저울, 미용=가위, 메모=쪽지)
- 사용자 원칙: 입구는 가운데 + 하나 / 매일 쓰는 건 한 번 탭 / 선택 칸은 접어두기 / 사진은 원할 때만 펼치기(병원 보고서는 예외로 크게) / 테두리 상자 남발 금지, 깔끔하게

## 프로토타입 (그대로 옮길 기준)
- `design/prototype/` 안에 화면별 HTML 파일과 `canvas.json`이 있어. 각 파일 맨 아래 `class Component` 안에 상태와 예시 데이터가 있어서 화면 동작을 그대로 볼 수 있어.
- 화면 목록: 1 홈(Main) · 2 + 기록하기(Add) · 3 병원 기록(Hospital) · 4 구토 기록 상세(Detail) · 4-1 비슷한 기록 찾는 중(LoadingSimilar) · 5 찾기 채팅(Search) · 6 토리 프로필(Profile) · 7 기록 탭 달력(Records) · 8 구토 기록 입력(VomitForm) · 8-1 AI 분석 중(LoadingAI) · 9 AI 분석 결과(Analysis) · 10 유사 기록 결과(Similar) · 11 병원 제출용 요약(Summary) · 12 반려견 관리(Pets) · 13 AI 서버 설정(Server) · 14 로그인(Login) · 15 디자인 시스템(DesignSystem)
- 원본 캔버스(계속 고칠 수 있음): https://claude.ai/artifact/XY6LRW8RcsRMV1dDu5WU8Q

## 코드 모드에서 끝낸 일 (2026-11-11)
- 테마를 새 디자인 시스템으로 교체 (`app_theme.dart`: `AppColors`, `AppType`, `RecordKind`), DM Sans 폰트 추가
- 공용 부품: `dark_frame.dart`(어두운 상단 + 흰 시트), `app_bottom_bar.dart`(곡선 5칸), `app_icons.dart`(프로토타입 SVG, flutter_svg), `screen_parts.dart`(AppPage · ActionButton · choiceChip · SegmentedBar 등), `progress_view.dart`(퍼센트 원 + 단계), `timeline_row.dart`
- 프로토타입 1~14 화면을 모두 옮김: 홈 · + 시트 · 병원 기록 · 상세 · 비슷한 기록(찾는 중 + 결과) · 찾기 채팅 · 프로필 · 기록 탭 달력 · 구토 입력 · AI 분석 중 · 분석 결과 · 병원 요약 · 반려견 관리 · 서버 설정 · 로그인
- 경로: `/`(홈) `/record` `/edit` `/analyzing` `/analysis` `/detail` `/similar` `/history` `/hospital` `/food` `/daily` `/search` `/pet`(프로필) `/pets` `/server` `/summary` `/photos` `/prevention` `/notifications`

## 기능별 상태 (남은 일은 각 항목의 '아직 없는 것')
> `design/TASK_ai_search_progress.md`(찾기 도우미 서버 AI + 분석 진행 단계)는 3 · 4번으로 끝났다.
1. **병원 기록 · 오늘 컨디션**: `supabase/add_life_records.sql` 실행 완료 → 서버(`hospital_visits`, `daily_conditions`)에 저장된다. 서버에 못 올린 기록은 기기(SharedPreferences)에 보관하고, 테이블이 생기면 다음 앱 실행 때 자동으로 올린다 (`demo_store.dart`의 `_syncLife`, `LifeRepository`). 아이폰에 다시 깔 때는 `flutter install` 대신 `xcrun devicectl device install app`을 써야 기기 보관분이 안 지워진다.
2. **먹는 것 · 일상**: 화면은 만들었다 (`food_form_screen.dart` `/food`, `daily_form_screen.dart` `/daily`, 프로토타입 FoodForm · DailyForm). `supabase/add_food_daily.sql` 실행 완료(2026-11-12) → 서버(`food_logs`, `daily_logs`)에 저장된다. 서버에 못 올린 기록은 기기에 보관했다가 자동으로 올린다 (`state/life_box.dart`의 `LifeBox`).
   - 먹는 것 사진과 '3일 동안 지켜보기' 저녁 알림은 5번에서 만들었다. 홈 컨디션 칸의 "바꾼 지 N일째 · 지켜보는 중"과 구토 상세의 "N일 전 사료를 바꿨어요"도 있다.
   - **칩 규칙**: `screen_parts.dart`의 `choiceChip()`이 기본으로 따른다 (고른 칩 = 살구 #FFF1E9 + 글씨 #E0571A + 테두리 #FEC4A7, 안 고른 칩 = 회색 #F4F4F4). 진한 주황 칩은 입력이 아닌 기록 탭 거르기에만 `filled: true`로 쓴다.
   - **진행 화면**: `progress_view.dart`에 그라데이션 원 + 강아지 그림(`SniffingDogs`, LoadingSimilar 프로토타입의 SVG) 반영. AI 분석 중 · 비슷한 기록 찾는 중 둘 다 같은 그림을 쓴다.
3. ~~찾기 도우미 서버 AI~~ **완료 (2026-11-19)**: 서버 `POST /search/plan`(질문 → 조건 JSON) · `POST /search/answer`(찾은 기록만 보고 2문장 답, used_ids는 보낸 기록 id만). 서버 소스 `search.py`, `engine.generate_text`, `prompts.json`의 `search_plan`·`search_answer`. 앱 `SearchAssistant`(`services/record_search.dart`): plan → `applySearchPlan`으로 기기에 올라온 기록(서버에서 받은 것 + 기기 보관분) 거르기 → answer → used_ids 순 카드. 서버가 꺼져 있거나 답이 너무 늦으면(7번 참고) 예전 낱말 검색(`searchRecords`)으로 폴백하고 "AI 서버와 연결되지 않아 낱말로만 찾았어요" 표시. 속도(2026-12-03, 맥에서 직접 잼): plan 약 2~3초, answer 약 2~3초(모델에는 긴 id 대신 r1, r2 번호를 보내고 서버가 원래 id로 바꾼다). `engine.generate_text`가 지시문을 다시 읽지 않도록 캐시하고(`text_states`), 서버가 켜질 때 미리 읽는다(`warm_search`). 날짜가 바뀐 뒤 첫 질문은 plan이 약 7~9초.
4. ~~AI 분석 중 퍼센트~~ **완료 (2026-12-03, 아이폰 확인)**: 서버 `POST /analyze?stream=1`이 `text/event-stream`으로 `received` → `extracting` → `summarizing` → `done`(result) 또는 `error`(status)를 보낸다(`server.py`의 `analyze_stream`). 앱은 `photo_analysis_service.dart`의 `analyze(onStep:)`가 읽고, 퍼센트 계산은 `services/analysis_progress.dart`(0→15 · 15→80 · 80→100, 단계 안은 지난 평균 시간, 100은 done에서만). 단계를 안 주는 옛 서버면 시간 어림으로 폴백. 실제 모델로 특징 살펴보기 약 7.4초, 정리는 거의 0초. 비슷한 기록 찾기는 실제 진행(사진 N / M개)을 쓴다.
5. **사진 · 예방 일정 · 알림** (2026-11-12 만듦, 프로토타입 Photos · Prevention · Notifications)
   - `supabase/add_photos_prevention.sql` 실행 완료(2026-12-02) → 서버에 저장된다: `hospital_visits.photos`, `food_logs.photos`(jsonb), `preventions` 테이블, 저장소 `record-photos/내아이디/…` 폴더 정책. 서버에 못 올린 사진 기록과 예방 일정은 기기에 보관했다가 자동으로 올린다.
   - 사진: `photos_screen.dart`(`/photos`, `PhotosArgs`로 병원 '결과지/영수증/기타' · 먹는 것 '사진/영수증/기타'), `attachment_image.dart`, 모델 `Attachment`. 아직 못 올린 사진은 `services/attachment_files.dart`가 앱 문서 폴더에 파일로 보관(기록에는 파일 이름만). 서버 경로는 `내아이디/visit-<id>/<사진id>.jpg`, `food-<id>`. 기록에서 뺀 사진은 저장소에서도 지운다. 병원 요약의 '사진 크게 넣기'에 '결과지' 사진이 들어간다.
   - 예방 일정: `prevention_screen.dart`(`/prevention`), 모델 `Prevention`(주기 · 미리 알림 · '했어요' → `Prevention.after`로 다음 날짜). 홈 '다가오는 일정'은 예방 일정 + 병원 다음 방문일에서 온다. 병원 기록에서 '접종 · 예방'을 고르면 "어떤 예방이었나요?" 칩(방문일 ±14일 일정 미리 체크) → 저장 때 그 일정을 '했어요' 처리.
   - 알림: `notifications_screen.dart`(`/notifications`, 종 `NotificationBell` — 홈 · 기록 · 토리 탭). 목록은 저장하지 않고 기록에서 계산한다(`DemoStore.notices`: 예방 D-3 이내, 재검 21일 이내, 병원 가기 7일 전 요약, 7일 안 AI 분석). 읽음 표시는 기기 저장(`notice_read`). 맨 위 '지켜보는 중' 카드에서 바로 오늘 컨디션 저장.
   - 휴대폰 알림: `services/notification_service.dart`(flutter_local_notifications). 기록이 바뀔 때마다(`DemoStore.onRemindersChanged`) 앞으로의 알림을 다시 잡는다: 지켜보기 3일 동안 저녁 질문(기본 오후 8:00, 그날 컨디션을 답했으면 빠짐), 예방 일정 미리 알림(당일/하루 전/3일 전, 기본 오전 9:00). 알림 화면 '알림 설정'에서 켜고 끄기와 시각. 알림을 누르면 알림 화면이 열린다. 처음 알림을 잡을 때 iOS 알림 허용을 묻는다.
   - 알림 읽음은 서버에 남는다(10번). 아직 없는 것: 사진 크게 보기(누르면 종류 바꾸기만), AI 분석 끝남 푸시(분석은 앱을 보는 중에 끝나므로 목록에만).
6. ~~시드 데이터 '식후' → '식사 후'~~ 스크립트와 서버 기록 19개 모두 수정 완료(2026-12-03).

7. **점검에서 고친 것 (2026-12-03)**
   - 건강 이상 입력(`record_form_screen.dart`)에서 구토 · 설사를 고른다(`healthKinds`, 기침은 사용자가 빼기로 함). AI 분석 · 관찰 특징 · 비슷한 기록은 구토만(`HealthRecord.isVomit`). 설사는 사진이 선택이다.
   - 찾기 탭을 열면 `POST /search/warm`으로 모델을 미리 깨운다(쉬는 동안 맥이 모델 메모리를 압축해 첫 plan이 23.7초 걸린 적 있음). 앱은 `/health`로 켜져 있는지 5초 확인 후 plan을 55초까지 기다린다(2026-12-03: 압축된 모델이 36.4초 걸려 35초에서 끊겼음). 앱을 열거나 다시 볼 때도 warm을 부르고(`app.dart` `_wakeAi`), `/health`가 안 되면 예비 주소로 한 번 더 확인한다. 8초 넘게 기다리면 '맥의 AI를 깨우고 있어요'를 보여준다. 늦으면 `slowNote`, 꺼져 있으면 `offlineNote`.
   - 사진은 카메라 / 앨범 중 고른다. 달력 · 시계는 한국어(`flutter_localizations`).
   - 횟수 질문("몇 번", "횟수")은 AI가 세지 않고 앱이 조건에 맞는 기록을 모두 센다(`countSearchPlan`). 서버는 plan만 쓴다.
   - 입력 화면(건강 이상 · 메모 · 병원 · 먹는 것 · 일상 · 사진 붙이기)은 바뀐 게 있는데 뒤로 가면 묻는다(`DiscardGuard`). 날짜는 오늘까지만, 미래 시간은 지금으로 맞춘다(`pickPastDate` · `notFuture`). 빈 병원 기록은 저장 안 됨(`HospitalVisit.isBlank`). 새 기록 식사 상태는 '모름'에서 시작.
   - 찾기 대화는 `DemoStore.searchChat`(반려견별, 앱을 켜 둔 동안). 지난 날 컨디션은 기록 탭에서 날짜를 고르면 남긴다(`setMood(on:)`). 최근 체중을 지우면 프로필 체중도 되돌린다(`_undoPetWeight`). 동작 없던 왼쪽 위 네모 아이콘은 뺐다.
   - 오프라인 시작(아이폰 비행기 모드 확인): 서버에서 받은 기록을 기기에 남긴다(`saveSnapshot`, SharedPreferences `snapshot_<사용자>`, 로그아웃하면 지움). 인터넷이 없으면 `_restore` + 홈 안내. 생활 기록은 보관했다 올리고, 건강 이상 · 메모 저장과 서버 기록 삭제는 연결된 뒤에만.
   - 예비 서버 주소: 서버 `/health`의 `lan_url`을 `ServerConfig.learn`이 기억한다.
   - 비밀번호 찾기: 로그인 화면 → `resetPasswordForEmail`(redirect `geuttaedo://reset`) → `NewPasswordScreen`. **Supabase 대시보드 Authentication → URL Configuration → Redirect URLs에 `geuttaedo://reset` 등록 완료(2026-12-03, 아이폰에서 메일 링크로 비밀번호 변경 확인).** 링크는 app_links가 받으므로 Flutter 딥링크는 꺼 두었다(Info.plist `FlutterDeepLinkingEnabled`).
   - 지난 예방 일정은 '했어요'를 누를 때까지 홈에 'N일 지남'으로 남는다.

8. **디자인 평가 반영 (2026-12-03, 아이폰 확인)** — 고치기 전 백업 `~/Developer/geuttaedo_backup_20261203_before_review.tgz`
   - 구토도 사진이 선택이다. 사진 없이 저장하면 특징은 '미확인', 사진을 넣어야 AI 분석 버튼이 나온다. 상세에 '사진 추가', 분석 안 한 사진 기록은 'AI로 사진 분석하기'. 사진 없는 기록은 비슷한 기록 찾기에서 빠진다.
   - 홈 '전에 비슷했던 날 찾기'(`findQuestions`): 남긴 기록에 맞는 질문 2개 → `/search`(arguments = 질문)로 열려 바로 묻는다.
   - 유사 기록 카드(두 번째 시안): 'N가지 중 M가지가 같아요' + 같은 점 칩 → 다른 점(그때 굵게 · 지금 회색, `compareRecords`) → 그 무렵 있었던 일 → 아래 버튼 두 칸. 빽빽한 글 줄 시안은 가독성 때문에 버렸다.
   - 검색 범위 안내: 색이 들어간 구토 질문은 서버가 켜져 있든 꺼져 있든 앱이 저장된 색으로 거른다(`questionColor`, `_isColoredVomit`). 서버 낱말은 하나만 맞아도 통과라 색을 못 걸렀었다. 색 미확인 기록을 뺐으면 `colorNote`, 서버가 다른 종류로 알아들어 못 걸렀으면 `colorMissedNote`를 답 아래 작은 글씨로 보여준다. 비슷한 기록 위에는 '사진이 있는 기록을 기준으로 비교했어요' + 사진 없는 구토 기록 수.
   - 하단바는 모든 칸에 이름을 늘 보여준다(곡선은 그대로). 상단 여백과 홈 인사 글자를 줄였다. 프로토타입 HTML도 맞췄다(홈 · 구토 입력 · 상세 · 유사 기록 · 찾기 · 하단바 · 상단 여백 · 디자인 시스템). 상세의 사진 없는 모습은 `Detail.dc.html`의 `noPhoto: true`. 온라인 원본 캔버스도 로컬 `design/prototype/`과 똑같이 올렸다(2026-12-03, 올리기 전 온라인본 백업 `~/Developer/geuttaedo_canvas_online_backup_20261203.tgz`).

9. **찾기 답변 날짜 정확성 (2026-12-03)** — 고치기 전 백업 `~/Developer/geuttaedo_backup_20261203_before_answer.tgz`, 서버 지시문 백업 `~/Developer/prompts_backup_20261203.json`
   - 모델이 '10월 8일 … 다음 날 10월 14일'처럼 틀린 문장을 쓴 적이 있다(지시문 예시의 '다음 날'과 같은 말이라 예시에서 뺐다). 이제 날짜는 앱이 기록에서 쓴다: 색이 들어간 구토 질문은 `_colorAnswer`가 개수 제한 없이 모두 찾아 답하고(모델 answer 안 부름), '언제' 질문은 `_foundText`, 그 밖의 모델 문장은 `answerMatchesRecords`로 날짜 · 간격 · 횟수가 기록에 없으면 버린다.
   - 조건 문구는 `_tidyLabel`로 '=' 과 겹치는 말을 뺀다. 답 왼쪽 빈 원을 뺐고, 추천 질문은 첫 질문 뒤에 맨 아래 '추천 질문 보기'로 접힌다. 프로토타입 `Search.dc.html`도 맞췄다(온라인 캔버스는 아직).

## 앱 아이콘 (2026-12-03 확정: 시안 G)
- **적용 완료 (2026-12-03)**: iOS · 안드로이드 아이콘을 만들었다. 주의: `flutter_launcher_icons`를 다시 돌리면 `ios/Runner.xcodeproj/project.pbxproj`의 `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS`를 `AppIcon`으로 바꿔 놓으니 `YES`로 되돌린다.
- 주황 그라데이션 바탕 + 기울어진 폴라로이드 안 강아지 얼굴. 원본 `design/app_icon/final_G.svg`, 미리보기 `design/app_icon/final_preview.png`
- 파일: `assets/icon/app_icon.png`(1024, 투명 없음 — iOS용), 안드로이드 적응형 `assets/icon/app_icon_foreground.png`(투명 바탕, 안전 영역 72%) + `assets/icon/app_icon_background.png`. 설정은 `pubspec.yaml`의 `flutter_launcher_icons`
- 다시 만들 때: `dart run flutter_launcher_icons` → 위 주의대로 `YES` 확인 → 아이폰에 다시 설치(`xcrun devicectl device install app`)

## 말투 메모
- 사용자는 "ㅎㅎ, ㅋㅋ, ~" 표현을 싫어해. 쓰지 말 것.

## 가족 공유 (2026-12-03)
고치기 전 백업 `~/Developer/geuttaedo_backup_20261203_before_family.tgz`
- 서버: `supabase/add_family.sql` 적용 완료(되돌리기 `add_family_rollback.sql`). `pet_members`(반려견 · 사람 · 가족 안 이름), `pet_invites`(8자리 코드, 3일). 모든 기록 표의 권한이 '내가 만든 것' → '내가 가족인 반려견의 것'(`is_pet_member`). 가족은 모두 같은 권한(사용자 결정). 기록의 `user_id`는 처음 남긴 사람으로 고정(`keep_author` 트리거). 반려견을 등록하면 등록한 사람이 첫 가족(`add_pet_creator`). 사진은 내 폴더 + 내가 가족인 반려견 기록의 사진만(`can_see_record_photo`). 초대 · 가입은 RPC `create_pet_invite` · `join_pet`. 오늘 컨디션은 반려견마다 하루 하나(마지막에 남긴 사람).
- 서버 확인(SQL로 두 사람을 흉내, 되돌림): 가입 전 0건 · 초대 거절, 틀린 코드 거절, 가입 후 그 반려견 기록 · 사진만 보임, 다른 반려견 안 보임, 남의 이름으로 저장 거절, 고쳐도 작성자 유지, 나가면 다시 안 보임. 기존 계정이 보는 기록 수는 그대로.
- 앱: `FamilyRepository`(`services/family_repository.dart`), 화면 `family_screen.dart`(`/family`, 토리 탭 '가족과 함께 기록'), 첫 반려견 등록 화면의 '가족에게 초대 코드를 받았어요'. 다른 가족이 남긴 기록은 목록 · 찾기 카드 · 상세에 '엄마 기록'처럼 보인다(`DemoStore.authorOf`, 혼자면 안 보임). 앱을 다시 보면 1분에 한 번까지 다시 받아온다(`refresh`). 다른 반려견이 없으면 나가기 버튼은 없다. 테스트 `test/family_test.dart`.
- 프로토타입 `Family.dc.html`(캔버스 18번) 추가, `Profile.dc.html`에 메뉴 줄.
- 작성자 표시 확장: 컨디션(`daily_conditions.user_id` = 마지막에 남긴 사람, `DemoStore.moodAuthorOf`, 홈 컨디션 카드 · 타임라인)과 예방 일정(`Prevention.by`, 카드 둘째 줄 '엄마 기록'). 프로토타입 `Prevention.dc.html`도 맞춤.
- 실시간 반영: `supabase/add_realtime.sql` 적용 완료(되돌리기 `add_realtime_rollback.sql`) — 가족 표 8개를 `supabase_realtime`에 넣음. 앱은 `FamilyRepository.watchChanges`로 듣고, 바뀌면 2초 모았다가 `load()`(겹치면 하나로). 혼자 쓰는 동안은 `pet_members` 변경만 반응. 테스트 `test/family_test.dart`.
- 온라인 캔버스에 `Search` · `Profile` 최신본, `Family`(18번), `Prevention` 올림.
- 2026-12-03 실제 확인: 아이폰(내 계정) + 시뮬레이터(새 계정, 초대 코드로 가족)에서 실시간 반영이 되는 것을 사용자가 확인.

## 알림 읽음 서버 저장 (2026-12-03)
고치기 전 백업 `~/Developer/geuttaedo_backup_20261203_before_notice_reads.tgz`
- 알림 목록은 저장하지 않는다: 이미 서버에 있는 기록(가족 것 포함)에서 계산하므로 어느 기기에서나 같다. 기기에만 있던 것은 읽음 표시였다.
- 서버: `supabase/add_notice_reads.sql` 적용 완료(되돌리기 `add_notice_reads_rollback.sql`). `notice_reads`(user_id, notice_id = 앱의 `Notice.id`). 읽음은 사람마다 따로다(엄마가 읽어도 내 알림은 안 읽음). 이 프로젝트는 새 표에 `grant ... to authenticated`가 따로 필요하다.
- 서버 확인(SQL로 두 사람 흉내, 되돌림): 내 읽음만 보임, 같은 알림을 두 번 읽어도 한 줄, 남의 이름으로 저장 거절, 로그인 안 하면 못 읽음.
- 앱: `NoticeReadRepository`(`record_repository.dart`, Supabase 구현). `DemoStore._syncReads`가 불러올 때마다 서버 읽음을 합치고 기기에서만 읽은 것을 올린다. 못 올린 것은 기기(`notice_read_<사용자>`)에 두었다가 다음에 올린다. 예전 사람 구분 없는 `notice_read`는 지금 사용자 것으로 옮긴다. 테스트 `test/notice_read_test.dart`.
- 아이폰에서는 아직 확인 안 함. 화면은 그대로라 프로토타입 변경 없음.

10. **증상 전후 타임라인 · 월간 건강 리포트 (2026-12-03)** — 고치기 전 백업 `~/Developer/geuttaedo_backup_20261203_before_timeline_report.tgz`
   - 기록 상세(건강 이상)에 '앞뒤로 있었던 일'(`components/around_timeline.dart`): 이 기록을 가운데 두고 앞뒤 3일 기록(`eventsAround`, 컨디션 '보통'은 뺌)을 날짜 · 점 · 선으로 잇는다. 사료 변경 · 새 간식은 보라 바탕으로 굵게 표시하고, 6개가 넘으면 이 기록에 가까운 것부터(사료 변경은 늘 포함, `nearestEvents`) 보여주고 'N개 더 보기'. 예전 보라 안내 상자("N일 전 사료를 바꿨어요")는 이 안으로 합쳤다. 아래에 "원인을 뜻하지는 않아요" 안내.
   - 월간 리포트 `/report`(`screens/report_screen.dart`, 숫자 계산은 `services/health_report.dart`의 `buildMonthReport`, `DemoStore.monthReport`): 달 고르기(기록이 있는 첫 달 ~ 이번 달) → 구토 · 설사 횟수와 지난달 비교 → 최근 4개월 막대 → 체중(그달 마지막 값, 그 전 값과 비교) → 컨디션 비율 → 병원 방문 · 사료 변경 · 구토 사이 평균 간격. 모두 앱이 기록에서 센다.
   - 입구는 토리 탭 '병원 제출용 요약' 아래 카드 하나. 달 초 일주일(1~7일)은 막 끝난 지난달 리포트를 보여준다.
   - 프로토타입: `Report.dc.html`(19 월간 건강 리포트, 캔버스 0,2048) 추가, `Detail.dc.html` 타임라인, `Profile.dc.html` 리포트 카드. 온라인 캔버스는 아직.
   - 시뮬레이터는 로그인이 필요해 확인하지 못했고, 데모 데이터를 실제 글꼴로 그린 이미지로 확인했다. 실제 계정 데이터로 아이폰 확인은 아직.

## 서비스 원칙과 기록 부담 줄이기 (2026-12-03)
- 원칙 5개는 `CLAUDE.md` '서비스 원칙'에 둔다.
- 점검: 지금 앱에는 미완료 표시 · 연속 기록 · 매일 독촉 알림이 없다. 반복 알림은 '지켜보기' 3일 동안의 저녁 질문(끌 수 있음)과 예방 일정뿐.
- 홈 컨디션 칸에 오늘 남긴 건강 이상을 한 줄로 보여준다("오늘 구토 1번 기록돼 있어요", `DemoStore.todaySymptomNote`). 컨디션을 자동으로 정하지는 않는다. 프로토타입 `Main.dc.html`도 맞춤.

## 약 복용 관리 (2026-12-03)
고치기 전 백업 `~/Developer/geuttaedo_backup_20261203_before_medication.tgz`
- 서버: `supabase/add_medication.sql` 적용 완료(되돌리기 `add_medication_rollback.sql`). 병원 기록에 `med_track` `med_start` `med_days` `med_times`, 새 표 `medication_doses`(반려견 · 병원 기록 · 날 · 처방 시간 '08:00' · 먹인 때 · 먹인 사람). 권한은 다른 가족 표와 같이 `is_pet_member`, 작성자 고정(`keep_author`), 실시간 반영 표에 추가. 병원 기록을 지우면 복용 기록도 지워진다.
- 서버 확인(SQL로 흉내, 되돌림): 가족은 남기고 봄, 남의 이름으로 저장 거절, 가족 아닌 사람 0건 · 저장 거절, 잘못된 시간 글자 거절.
- 앱: 병원 기록 '처방 약' → 시트(`components/medicine_sheet.dart`). 약 이름만 남기거나 '복용 관리'를 켜서 첫 복용일 · 기간(일) · 먹일 시간(아침 08:00 · 점심 13:00 · 저녁 19:00 · 자기 전 22:00 + 직접 고른 시간). 복용 기록은 `LifeBox<MedDose>`(못 올린 것은 기기에 두었다가 올림).
- 홈 '오늘의 약'(`components/today_meds_card.dart`): 처방 기간에만, 빠른 기록 아래 · 컨디션 위. 시간마다 '먹였어요' 한 번 탭 → '엄마 · 오전 8:12'와 초록 체크(누르면 지울지 물음). 같은 시간 기록이 둘이면 주황 '두 번 기록됨 · 엄마 오전 8:12, 나 오전 8:15'. 못 올린 기록에는 '아직 가족에게 안 보여요'. 인터넷 없이 시작했으면 카드 위에 안내가 나오고, '먹였어요'를 누르면 먼저 가족에게 확인하라는 창을 띄운다.
- 병원 기록을 다시 열면 '12월 2일 ~ 12월 6일 · 3회 중 3회 복용 기록'(`DemoStore.doseCount`: 시간이 지난 것 + 미리 남긴 것만 센다).
- 약 알림은 넣지 않았다: 다른 가족이 먹였을 때 다른 휴대폰에 이미 잡아 둔 로컬 알림은, 그 앱이 꺼져 있으면 지울 수 없다(서버 푸시가 필요). 홈 위젯도 같은 문제라 위젯 전에 정할 것.
- 테스트 `test/medication_test.dart`(7개). 프로토타입 `Main.dc.html` 오늘의 약 카드, `Hospital.dc.html` 처방 약 요약. 온라인 캔버스 · 아이폰 확인은 아직.

## 홈 화면 위젯 시안 (2026-12-04, 아직 만들지 않음)
- 프로토타입 `Widgets.dc.html`(20 홈 화면 위젯, 캔버스 3300,1640, 1270×1900). 온라인 캔버스에도 올림(이 보드와 canvas.json만). 생성 스크립트는 없음, HTML이 원본.
- 정함: 위젯에서 누르면 바로 서버에 올린다(A). 인터넷이 없으면 휴대폰에 두었다가 올림.
- 컨디션 버튼: 글자만 있던 칸 대신 동그란 표정 버튼, 왼쪽부터 별로 · 보통 · 좋음(사용자 결정. 별로 빨강 · 보통 회색 · 좋음 주황, 눈 + 입 선 그림). 고르면 꽉 찬 색 + 흰 얼굴 + 테두리, 나머지는 흐려짐. 작은 위젯(170pt)에 가로 세 개.
- 상태: 구토를 남긴 날 빨간 줄(컨디션은 비워 둠), 사료 지켜보기 보라 줄, 가족이 남겼으면 '보통 · 엄마'.
- 중간 위젯 C로 정함: 왼쪽 표정 버튼 + 오른쪽 칸이 그때 필요한 것 하나(약 기간 → 다음 약 · 먹였어요, 일정 3일 안 → D-day, 그 밖 → 건강 이상 기록하기). 보드에 A(오늘 한눈에) · B(빠른 기록 3개)도 비교용으로 남겨 둠.
- 남은 것: 앱 홈 컨디션 칸도 같은 표정 버튼 · 같은 순서로 맞출지.
- 온라인 캔버스에 아직 없는 로컬 변경: `Main`(오늘의 약 · 구토 한 줄), `Hospital`, `Detail`, `Profile`, `Report`.

## 홈 화면 위젯 만들기 (2026-12-04)
고치기 전 백업 `~/Developer/geuttaedo_backup_20261204_before_widget.tgz`
- 서버 `supabase/add_widget.sql` 적용 완료(되돌리기 `add_widget_rollback.sql`). `widget_tokens`(열쇠 해시 · 주인), 함수 `widget_register`(로그인한 앱만) · `widget_revoke` · `widget_today` · `widget_set_mood` · `widget_give_dose`(공개 키 + 열쇠). 모두 열쇠 주인이 그 반려견 가족인지 확인. 앱 로그인 토큰을 위젯과 나누지 않은 까닭: 둘이 갱신하다 부딪치면 로그아웃될 수 있다.
- 서버 확인(SQL로 흉내, 되돌림): 열쇠 표 직접 읽기 막힘, 익명 등록 막힘, 틀린 · 짧은 · 빈 열쇠 막힘, 처방 아닌 병원 기록에 먹였어요 막힘, 컨디션 저장 · 읽기 됨.
- 앱: `services/widget_bridge.dart` — 기록이 바뀌면 0.8초 모아 스냅샷(선택한 반려견, 오늘 건강 이상, 지켜보기, 처방 일정, 30일 안 일정 5개, 서버 주소 · 공개 키 · 열쇠)을 App Group에 적고 위젯을 다시 그린다. 앱을 열거나 다시 볼 때 위젯이 못 올린 것을 올린다. 로그아웃하면 열쇠를 지우고 위젯을 비운다. 딥링크 `geuttaedo://record/health` → 구토 기록 화면(app_links를 직접 의존성으로 추가). 테스트 `test/widget_bridge_test.dart`.
- iOS: `AppDelegate.swift`의 `WidgetBridge`(채널 `geuttaedo/widget`: save · takePending · putPending · clear). 위젯 `ios/GeuttaedoWidget/`(`Shared.swift` 스냅샷 · 서버 호출 · 못 올린 것, `Intents.swift` 표정 · 먹였어요, `GeuttaedoWidget.swift` 화면). 작게: 표정 버튼(별로 · 보통 · 좋음). 중간: 왼쪽 표정 + 오른쪽 약 → 3일 안 일정 → 건강 이상 기록하기. 위젯은 30분마다(아이폰이 허락하는 만큼)와 자정 직후 다시 그린다.
- Xcode: 사용자가 Widget Extension 대상과 App Group을 만들었고, 위젯 최소 iOS를 17.0으로, Runner의 'Embed Foundation Extensions' 단계를 'Thin Binary' 앞으로 옮겼다. 릴리스 빌드 · 아이폰 설치 완료, 위젯 동작은 아직 확인 안 함.

### 위젯이 늘 '로그인하면…'으로 뜨던 문제 (2026-12-04)
- 원인: 앱은 기록이 바뀔 때만 위젯에 자료를 보냈는데, 듣기 시작한 시점에 이미 기록을 다 불러온 뒤라 한 번도 보내지 않았다
- 고침: 앱을 켤 때와 앱으로 돌아올 때(`resumed`) `WidgetBridge.update`를 한 번 부른다. 시뮬레이터에서 열쇠 등록 · App Group 저장 확인

### 위젯 2단계: 접기 · 산책했어요 (2026-12-04)
- 정한 것: 컨디션을 남기면 표정이 접힌다(작게: 한 줄 + 산책했어요, 중간: 고른 얼굴만 크게). '바꾸기'를 누르면 세 얼굴이 30분 동안 다시 펼쳐진다(`EditMoodIntent`, 위젯 안에서만)
- 중간 위젯은 '나': 오른쪽 칸의 평소 모습을 산책했어요 · 건강 이상 두 칸으로. 약 기간 · 일정 3일 안에는 그것만
- 산책했어요(`AddWalkIntent`)는 바로 서버에 남긴다: `supabase/add_widget_walk.sql`의 `widget_add_walk`(시간은 그 반려견의 지난 산책 시간, 없으면 30분. 기분 · 배변은 비움). `widget_today`에 오늘 산책 목록 · 몇 분으로 남을지(`walk_minutes`)를 더했다(오늘 기준은 기기 시간대 `p_tz`)
- 인터넷이 없으면 pending에 type 'walk'(pet, at, id)로 쌓고, 위젯이 다시 그려질 때나 앱을 열 때 올린다. 같은 id는 두 번 들어가지 않는다
- 앱에서 산책을 남기면 스냅샷의 `walks` 수가 바뀌어 위젯이 다시 그려진다
- 시험: 다른 열쇠 · 내 반려견이 아닌 곳 · 3일보다 오래된 시각은 막힘, `widget_walk_minutes`는 직접 못 부름

### 약 복용: 확인 시각 · 동시 기록 · 중복 기록 (2026-12-04)
고치기 전 백업 `~/Developer/geuttaedo_backup_20261204_dose_lock.tgz`
- 계기: 위젯이 서버 기록을 못 받으면 복용 기록을 빈 것으로 보고 '먹였어요'를 그대로 보여줬다(다른 가족이 먹였어도). 두 사람이 동시에 누르면 둘 다 '첫 기록'으로 알았다.
- 사용자 결정: 이미 기록된 시간에 또 눌러도 **저장하고 경고**(실제로 두 번 먹였다면 그것도 건강 기록, 저장을 막지 않는다). '최신'이라고 단정하지 않고 **마지막 서버 확인 시각**을 보여준다. 표현은 늘 '복용 기록 없음'. 확인 창 · 입력 칸은 늘리지 않는다. 앱이 중복 투약을 막는다고 쓰지 않는다.
- 서버 `supabase/add_dose_lock.sql`(되돌리기 `add_dose_lock_rollback.sql`, 2026-12-04 적용 완료): `medication_doses` insert 트리거가 '처방 · 날짜 · 시간'별 `pg_advisory_xact_lock`을 건다. 앱(이전 버전 포함) · 위젯 · 오프라인 올리기 모두 같은 insert를 거치므로 저장 경로와 상관없이 같은 잠금. 이전 앱의 직접 저장은 막지 않았다(막으면 이전 앱에 남은 오프라인 기록이 못 올라감). `widget_give_dose`는 저장 뒤 그 시간의 기록 전부(jsonb)를 돌려준다(void → jsonb). `widget_today` 복용 기록에 id.
- 위젯: 마지막으로 받은 복용 기록과 받은 시각을 App Group `doseCheck`에 둔다. 약 칸 = 확인 15분 안 '오전 8:05 확인 기준 · 복용 기록 없음' + 먹였어요 / 15분 지남 '가족 기록을 다시 확인해 주세요' + 기록 확인(`CheckDosesIntent`) / 확인 못 함 '인터넷 연결 없음 · 투약 전 가족에게 직접 확인해 주세요' + 먹였어요(기기에 두었다가 올림) / 같은 시간 2건 이상 '복용 기록 N건 · 실제로 두 번 먹였는지 가족과 확인해 주세요' + 앱에서 확인(다음 약 1시간 전까지). 15분이 지나는 순간의 화면도 타임라인에 넣고, 처방 시간 15분 전에도 다시 그린다. 로컬 복용 기록에 id를 넣어 서버 기록과 id로 합친다.
- 앱: 같은 시간 2건 이상이면 '복용 기록이 2건 있어요' + 줄마다 '이름 · 시각 · 지우기' + 안내. 지울 때만 확인. 통계 `doseCount`에 `extra`(두 번째부터의 건수) → 병원 기록 'N회 중 M회 복용 기록 · 중복 기록 K건'. 스냅샷에 오늘 복용 기록 수(`doses`)를 넣어 가족 기록이 앱에 들어오면 위젯도 다시 그린다. 앱의 저장 경로(테이블 upsert)는 그대로.
- 확인: `flutter analyze` 문제 없음, `flutter test` 114개 통과(중복 집계 · 2건 표시와 한 줄만 지우기 · 스냅샷 복용 수 추가), 시뮬레이터 빌드 성공. 위젯 화면 · 서버 잠금은 실제로 확인 전.
- 남은 것(이번에 안 함): 위젯 '먹였어요'가 권한 오류(가족에서 빠짐 등)여도 오프라인처럼 쌓이는 문제는 다음 '가족 탈퇴 후 위젯' 작업에서.
- 서버 시험(SQL로 흉내, 모두 되돌림 · 남은 시험 기록 없음 확인): 첫 기록 1건 → 이전 앱처럼 테이블에 바로 저장 → 위젯 또 누름 = 저장되고 3건 돌려줌, 같은 id 재전송은 늘지 않음, 다른 시간 기록과 섞이지 않음, `widget_today` 복용 기록에 id, 틀린 열쇠 막힘, `widget_slot_doses`는 anon이 못 부름. 테이블에 바로 저장한 뒤에도 그 '처방 · 날짜 · 시간' 잠금을 트랜잭션 끝까지 쥐고 있음(pg_locks).
- 두 요청을 정말 동시에 보내는 시험은 못 함: Supabase 도구가 SQL을 하나씩 차례로 실행한다(시각으로 확인). 잠금끼리 기다리는 것은 Postgres 기본 동작이라 위 확인으로 대신했다. 실제 확인은 아이폰 두 대(가족 둘)로 같은 시간에 '먹였어요'.


# 그때도 그랬개 — 반려견 생활 기록 앱 + AI (Flutter 리디자인)

자세한 작업 기록과 기능별 설명은 `design/HISTORY.md`에 있다. 필요할 때만 그 부분을 찾아 읽을 것.

## 위치
- 앱: 이 폴더. 테마 `lib/theme/app_theme.dart`(`AppColors` `AppType` `RecordKind`), 부품 `lib/components/`, 화면 `lib/screens/`, 상태 `lib/state/`(`demo_store.dart`), 서비스 `lib/services/`, 테스트 `test/redesign_test.dart`
- 프로토타입(화면 기준): `design/prototype/*.dc.html`, 온라인 캔버스 https://claude.ai/artifact/XY6LRW8RcsRMV1dDu5WU8Q
- 로컬 AI 서버 소스: `~/Documents/Codex/2026-10-01/chatgpt-conversation-6a9f6841-0be4-83ee-bb4b/local_server` (실행 `~/Library/Application Support/GeuttaedoAI`, 포트 8766, `http://jeong-yujin-ui-macbookair.local:8766`). Qwen3-VL-8B(MLX) 특징 분석 · Qwen3-VL-Embedding-2B 유사 검색 · 지시문 `prompts.json`
- 백엔드 Supabase(일시정지되면 대시보드에서 resume), SQL은 `supabase/`. 시드 `~/Developer/seed_demo_records.py`

## 주의할 것
- 아이폰 재설치는 `flutter install` 말고 `xcrun devicectl device install app` (기기 보관 기록이 지워지지 않게)
- `dart run flutter_launcher_icons` 뒤에는 `project.pbxproj`의 `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS`를 `YES`로 되돌린다
- 시뮬레이터 빌드는 `flutter build ios --simulator`가 칩 검사에서 실패한다. `ios/`에서 `xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug -sdk iphonesimulator -derivedDataPath ../build/sim ARCHS=arm64 ONLY_ACTIVE_ARCH=YES build`
- 딥링크는 app_links가 받는다(Info.plist `FlutterDeepLinkingEnabled` 꺼 둠, `geuttaedo://reset`)
- 서버에 못 올린 생활 기록 · 사진 · 예방 일정은 기기에 보관했다가 자동으로 올린다(`LifeBox`, `_syncLife`)
- 찾기 답의 날짜 · 횟수는 앱이 기록에서 계산한다. 모델 문장은 `answerMatchesRecords`로 검사한다
- 약 복용: 처방 일정은 병원 기록 칸(`med_track` `med_start` `med_days` `med_times`), 먹인 기록은 `medication_doses`(같은 시간 두 기록도 지우지 않음). 홈 '오늘의 약'은 처방 기간에만. 통계 문구는 'N회 중 M회 복용 기록 · 중복 기록 K건'(안 먹인 것과 기록 안 한 것을 구분할 수 없으므로). 같은 시간 기록이 둘 이상이어도 저장하고 '복용 기록이 N건' + 줄마다 지우기. insert마다 트리거 잠금(`add_dose_lock.sql`). 위젯은 '최신' 대신 마지막 서버 확인 시각을 보여준다
- 가족 공유: 기록 권한은 '내가 가족인 반려견'(`is_pet_member`, `supabase/add_family.sql`). 조회에 `user_id` 조건을 붙이지 말 것. `user_id`는 처음 남긴 사람(작성자 표시용)
- 홈 화면 위젯: Xcode 대상 `GeuttaedoWidgetExtension`(폴더 `ios/GeuttaedoWidget`, iOS 17, App Group `group.com.geuttaedo.geuttaedoGeuraetgae`). 위젯은 앱 로그인 토큰 대신 '위젯 열쇠'로 `widget_*` 함수만 부른다(`supabase/add_widget.sql`, 산책 `add_widget_walk.sql`). 앱 → 위젯 데이터는 `WidgetBridge`(Dart) · `AppDelegate`의 `geuttaedo/widget` 채널. Runner 빌드 단계에서 'Embed Foundation Extensions'는 'Thin Binary'보다 앞에 둔다
- 큰 변경 전에는 `~/Developer/geuttaedo_backup_<날짜>_<이유>.tgz`로 백업

## 디자인 시스템 (자세한 건 `DESIGN.md`, 프로토타입 15 DesignSystem)
- 주황 `#FD6B22`(단계 #FD894E #FEA67A #FEC4A7 #FFE1D3 #FFF1E9), 어두운색 `#1B1D21`, 보조 글자 `#76777A`, 테두리 `#E8E8E9`, 회색 칸 `#F4F4F4`/`#F7F7F8`, 비활성 `#D9D9D9`, 성공 `#4EBF67`(성공 표시에만), 삭제 `#FF3D00`, 주의 `#FF6629`
- 기록 종류: 건강 이상 `#FF4D4D`/`#FFEDED` · 병원·약 `#3E8CFF`/`#EAF2FF` · 먹는 것 `#BA58FE`/`#F6EAFF` · 일상 `#4EBF67`/`#E9F7EC` · 메모 `#9A9DA3`/`#F4F4F4`
- 글꼴 DM Sans(영문·숫자) + Noto Sans KR. 화면 틀: 어두운 상단 + 위 모서리 32px 흰 시트. 하단바 5칸(홈 · 기록 · + · 찾기 · 토리), 이름 늘 보임
- 칩: `choiceChip()` 기본(고름 = #FFF1E9 바탕 + #E0571A 글씨 + #FEC4A7 테두리). 진한 주황 `filled: true`는 기록 탭 거르기에만
- 원칙: 입구는 가운데 + 하나 / 매일 쓰는 건 한 번 탭 / 선택 칸은 접어두기 / 사진은 원할 때만 펼치기(병원 요약은 크게) / 테두리 상자 남발 금지
- 앱을 고치면 프로토타입 HTML도 맞춘다

## 서비스 원칙 (2026-12-03 확정, 기능을 더할 때의 기준)
1. 아무 일도 없는 날에는 기록하지 않아도 된다 — 미완료 표시, 연속 기록, 기록 독촉 알림 금지
2. 같은 정보를 두 번 입력하지 않는다 — 한 번 넣은 정보는 앱이 여러 곳에 쓴다(병원 → 지출 · 재방문, 처방 → 복용 일정, 사료 변경 → 관찰 기간, 예방 완료 → 다음 날짜)
3. 반복되는 행동은 한 번의 탭으로 끝낸다
4. 필요한 기능은 필요한 순간에만 나타난다 (예: 약 카드는 처방 기간에만 홈에)
5. 보호자는 기록하고, 정리와 비교는 앱이 한다 — 앱이 컨디션 같은 판단을 대신 내리지는 않는다
- 매일 식사량 · 음수량 · 배변 횟수 · 수면 시간을 의무로 적게 하는 기능은 만들지 않는다
- 기록 시점: 컨디션 매일(선택) · 산책/체중 했을 때(선택) · 약 처방 기간에만(한 번 탭) · 구토/설사 생겼을 때 · 사료/병원 바뀌었을 때 · 예방 완료 때(한 번 탭)
- 다음 목표는 기능 확장보다 앱을 열지 않고 기록하기(위젯 → 잠금 화면 · 제어 센터 → 다이내믹 아일랜드 산책 · 분석)

## 남은 일
- 약 알림(처방 시간에 휴대폰 알림): 다른 가족이 먹였을 때 꺼진 앱의 알림을 지울 방법(푸시)이 없어 보류. 아이폰에서 약 기능 실제 확인
- 홈 화면 위젯: 표정 기록 · 접기 · 산책했어요는 아이폰 확인 끝(2026-12-04). 중간 위젯 약 '먹였어요' · '건강 이상 기록하기' 링크는 아직 확인 전, 위젯별 반려견 고르기(지금은 앱에서 고른 반려견), 앱 홈 컨디션 칸도 표정 버튼으로 맞출지. 그다음 잠금 화면 · 제어 센터 빠른 구토 기록, 산책 Live Activity — home_widget + WidgetKit + App Intents + App Group. 위젯에서 Supabase 로그인 · LifeBox 재사용 방법, 다른 가족이 먹였을 때 알림 취소 가능 여부를 먼저 확인
- 사진 크게 보기(지금은 누르면 종류 바꾸기만)

## 말투
- "ㅎㅎ, ㅋㅋ, ~" 쓰지 말 것

# 작업 지시: 찾기 도우미 서버 AI + 분석 진행 단계 (2026-11-19)

새 모델을 들이지 않는다. 맥 로컬 서버(MLX)의 **Qwen3-VL-8B를 글 전용으로도 그대로 쓴다.**
서버 소스: `~/Documents/Codex/2026-10-01/chatgpt-conversation-6a9f6841-0be4-83ee-bb4b/local_server` (`server.py`, `engine.py`, `prompts.json`)
실행 위치: `~/Library/Application Support/GeuttaedoAI` (소스를 고친 뒤 여기로 반영하고 `서버_다시시작.command`로 재시작). 포트 8766.

## 1. 찾기 도우미 (지금: `lib/services/record_search.dart` 기기 안 낱말 검색)

흐름: 질문 → (서버 Qwen) 검색 조건 JSON → (앱) Supabase에서 실제 기록 조회 → (서버 Qwen) 찾은 기록만 보고 답 문장

### 서버
- `POST /search/plan` 입력 `{ "question": "...", "today": "2026-11-19" }`
  출력 예:
  ```json
  {"kinds": ["건강 이상"], "then_kinds": ["병원·약"], "within_days": 3,
   "date_from": null, "date_to": null, "keywords": ["구토"], "condition": null,
   "sort": "latest", "limit": 5, "filter_label": "구토 → 3일 안 병원 방문"}
  ```
  - kinds: 건강 이상 / 병원·약 / 먹는 것 / 일상 / 메모 / 컨디션 중에서만
  - "저번에", "마지막으로" → sort latest, limit 1~3 / "최근 한 달" → date_from 계산
  - 모르겠으면 keywords만 채운다. JSON 외 글자 금지, 파싱 실패 시 1번 재시도 후 keywords 폴백
- `POST /search/answer` 입력 `{ "question": "...", "records": [ {id, date, kind, title, sub} ...] }`
  출력 `{ "text": "10월 2일에 공복 구토가 있었고, 다음 날 10월 3일에 병원에 갔어요.", "used_ids": [...] }`
  - 프롬프트 규칙: **records에 있는 내용만** 쓴다, 없으면 "저장된 기록에서 찾지 못했어요", 진단 · 원인 추정 · 약 권유 금지, 2문장 이내, 해요체
  - used_ids는 records에 있는 id만 허용(서버에서 걸러냄)
- 프롬프트는 `prompts.json`에 `search_plan`, `search_answer`로 추가. 기존 특징 프롬프트 B는 건드리지 않는다.
- 글만 넣는 경로라 이미지 없이 generate 하도록 `engine.py`에 텍스트 전용 함수 추가. 응답 시간 로그 남기기.

### 앱
- `record_search.dart`를 `SearchAssistant`로: plan 호출 → plan 조건으로 Supabase(health_records, hospital_visits, food_logs, daily_logs, daily_conditions) 조회 → answer 호출
- 화면(`search_screen.dart`)은 지금 모양 그대로: "찾은 조건 · {filter_label}" 칩, 답 말풍선, 기록 카드(used_ids 순), 아래 안내 문구
- 서버가 꺼져 있거나 시간 초과(15초)면 **지금의 낱말 검색으로 폴백**하고 "AI 서버가 꺼져 있어 낱말로만 찾았어요" 한 줄 표시
- 답 기다리는 동안 말풍선 자리에 점 세 개 애니메이션

## 2. AI 분석 진행 퍼센트 (지금: `analyzing_screen.dart` 시간 어림값)

- 서버에 단계 이벤트 추가. 방법은 둘 중 쉬운 것:
  - (가) `POST /analyze?stream=1` → `text/event-stream`으로 `{"step":"received"}`, `{"step":"extracting"}`, `{"step":"summarizing"}`, 마지막에 `{"step":"done","result":{...}}`
  - (나) `POST /analyze/jobs` → job_id, 앱이 `GET /analyze/jobs/{id}`를 0.5초마다 조회 (`step`, `result`)
- 앱 퍼센트 규칙: received 0→15, extracting 15→80, summarizing 80→100. 단계 안에서는 지난 실행 평균 시간으로 부드럽게 채우고, 다음 단계 이벤트가 오면 그 시작값으로 바로 맞춤. 100은 done 받을 때만.
- 단계 이름은 프로토타입과 같게: 사진 보내는 중 / 특징 살펴보는 중 / 결과 정리하는 중
- 스트림이 안 되는 상황(옛 서버)이면 지금 방식(시간 어림)으로 폴백
- 비슷한 기록 찾기는 이미 실제 진행(N/M개)이라 그대로

## 확인
- 서버: `test_server.py`에 /search/plan, /search/answer, 분석 단계 테스트 추가 (기록에 없는 걸 물으면 "찾지 못했어요"가 나오는지 포함)
- 앱: `flutter analyze`, 테스트 통과, 아이폰 설치 후 질문 3개로 확인
  - "저번에 토해서 병원 간 거 언제야?" / "컨디션 안 좋았던 날 언제였지?" / "피검사 마지막으로 한 게 언제야?"
- 끝나면 CLAUDE.md "아직 임시인 것" 3 · 4번을 완료로 고친다.

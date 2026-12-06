# 그때도 그랬개 · Claude 디자인 인계

2026-11-04 / Flutter UI 변경용. 이 묶음 작성 과정에서 실제 앱은 수정하지 않았다.

## Claude에 전달할 순서

1. `CLAUDE_PROMPT.md` 내용을 첫 메시지로 붙인다.
2. 이 폴더의 ZIP을 첨부한다. ZIP을 읽지 못하면 `DESIGN_SPEC.md`, `PRESERVE_FUNCTIONS.md`, `screenshots/`의 PNG를 따로 첨부한다.
3. 실제 Flutter 프로젝트를 Claude가 읽고 수정할 수 있게 연결한다. **이 묶음은 전체 Flutter 소스가 아니다.** GitHub에 현재 변경 사항이 모두 올라갔다고 가정하면 안 된다.

## 들어 있는 자료

- `prototype.html`: 브라우저에서 여는 클릭 시안. 로컬 파일로 열 수 있다. 아이콘 표시에는 외부 CDN 연결이 필요할 수 있다.
- `reference/prototype-fragment.html`: 편집 가능한 시안 원본. HTML 조각이므로 단독 실행용 파일은 아니다.
- `DESIGN_SPEC.md`: 채택한 색·배치·글자·버튼·모션과 적용 범위.
- `PRESERVE_FUNCTIONS.md`: 기존 기능 유지 목록, 시안과 실제 앱의 차이, 확인 항목.
- `CLAUDE_PROMPT.md`: Claude에게 보낼 실행 요청문.
- `design-tokens.json`: Flutter 테마로 옮길 때 참고할 값.
- `screenshots/`: 실제 시안을 렌더링한 주요 화면. 사진은 개인정보 없는 미리보기 자리이며 실제 구토 사진을 포함하지 않는다.
- `PROJECT_CONTEXT.md`: 이전에 정리한 앱·모델 실험 인계. UI 변경 범위를 넘어 모델이나 서버를 바꾸라는 요청이 아니다.

## 우선순위

사용자 요구 및 `DESIGN_SPEC.md` / 기능 보존 목록 → 실제 앱의 데이터·동작 → 시안 이미지와 HTML 순서로 판단한다. 시안의 생략·예시·미동작이 실제 기능 삭제의 근거가 될 수 없다.

## 실제 작업 위치

Flutter 프로젝트:
`/Users/jeong-yujin/.codex/.chatgpt-projects/g-p-6aa94dd4a9c881919b47ebde89a09282/flutter_app`

GitHub:
https://github.com/pongyujin/geuttaedo-geuraetgae

기존 파일에 수정·미추적 변경이 많다. 현재 상태부터 확인하고 다른 변경을 덮어쓰거나 reset하지 않는다. 사용자 비밀번호·인증 토큰·모델 가중치·개인 사진은 이 인계에 담지 않았다.

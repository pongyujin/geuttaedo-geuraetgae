<div align="center">

<img src="docs/report/img/icon.png" width="112" alt="그때도 그랬개 앱 아이콘" />

# 그때도 그랬개

**반려견 생활 기록 앱 + AI**

보호자는 기록만 하고, 정리와 비교는 앱이 합니다.<br/>
구토 사진의 특징을 읽고, 비슷했던 과거 기록과 그 무렵 있었던 일을 찾아 줍니다.

<br/>

![Flutter](https://img.shields.io/badge/Flutter-3.44-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Postgres%20·%20Storage%20·%20Realtime-3ECF8E?logo=supabase&logoColor=white)
![Qwen3-VL](https://img.shields.io/badge/AI-Qwen3--VL%20(MLX)-FD6B22)
![iOS](https://img.shields.io/badge/iOS-위젯%20(WidgetKit)-1B1D21?logo=apple&logoColor=white)

</div>

<br/>

<p align="center">
  <img src="docs/report/img/home.png" width="19%" alt="홈" />
  <img src="docs/report/img/add.png" width="19%" alt="기록하기" />
  <img src="docs/report/img/detail.png" width="19%" alt="기록 상세" />
  <img src="docs/report/img/similar.png" width="19%" alt="비슷한 과거 기록" />
  <img src="docs/report/img/search.png" width="19%" alt="기록 찾기 도우미" />
</p>

---

## 목차

- [만든 이유](#만든-이유)
- [서비스 원칙](#서비스-원칙)
- [주요 기능](#주요-기능)
- [화면](#화면)
- [AI는 이렇게 씁니다](#ai는-이렇게-씁니다)
- [기술 구성](#기술-구성)
- [실행하기](#실행하기)
- [폴더 구조](#폴더-구조)
- [디자인](#디자인)
- [라이선스](#라이선스)

## 만든 이유

반려견이 토하거나 설사를 하면 보호자는 "전에도 이랬던 것 같은데…"를 떠올리지만, 그게 언제였는지, 그때 무엇을 먹였는지, 병원에서 뭐라고 했는지는 흩어져 있습니다.
**그때도 그랬개**는 건강 이상 · 병원 · 먹는 것 · 일상을 한곳에 남기고, 필요한 순간에 "그때"를 찾아 줍니다.

## 서비스 원칙

| | 원칙 | 앱에서는 |
|:-:|---|---|
| 1 | 아무 일도 없는 날에는 기록하지 않아도 된다 | 연속 기록 · 미완료 표시 · 독촉 알림 없음 |
| 2 | 같은 정보를 두 번 입력하지 않는다 | 병원 기록 → 지출 · 재방문, 처방 → 복용 일정, 예방 완료 → 다음 날짜 |
| 3 | 반복되는 행동은 한 번의 탭으로 | 오늘 컨디션, 약 '먹였어요', 위젯 '산책했어요' |
| 4 | 필요한 기능은 필요한 순간에만 | 약 카드는 처방 기간에만 홈에 |
| 5 | 보호자는 기록하고, 정리와 비교는 앱이 | 판단(진단)은 하지 않고 기록을 정리 · 비교만 |

## 주요 기능

<table>
<tr>
<td width="50%" valign="top">

#### 🩺 다섯 가지 기록
- **건강 이상** — 구토 · 설사, 사진은 원할 때만
- **병원 · 약** — 방문 이유, 검사, 처방, 금액(지출 자동 합산)
- **먹는 것** — 사료 변경 시 3일 지켜보기
- **일상** — 산책 · 체중 · 미용
- **메모**

</td>
<td width="50%" valign="top">

#### 🔍 AI로 찾고 비교하기
- 구토 사진의 **색 · 거품 · 고형물 · 붉은 영역** 분석
- **비슷한 과거 기록** Top 3와 같은 점 · 다른 점
- 기록 상세의 **앞뒤로 있었던 일** 타임라인
- 대화로 묻는 **기록 찾기 도우미**

</td>
</tr>
<tr>
<td valign="top">

#### 💊 약 · 예방 일정
- 처방 기간에만 나타나는 **오늘의 약** 카드
- 'N회 중 M회 복용 기록 · 중복 기록 K건'
- 예방 일정 '했어요' → 다음 날짜 자동 계산
- 예방 · 재검 · 지켜보기 알림

</td>
<td valign="top">

#### 👨‍👩‍👧 가족 · 공유
- 초대 코드로 **가족과 함께 기록**, 실시간 반영
- 누가 남긴 기록인지 표시
- **병원 제출용 요약** 이미지 저장 · 공유
- **월간 건강 리포트**

</td>
</tr>
</table>

#### 📱 앱을 열지 않고 기록하기 — iOS 홈 화면 위젯

<p align="center">
  <img src="docs/report/img/widget_small.png" width="80%" alt="홈 화면 위젯" />
</p>

표정 버튼 한 번으로 오늘 컨디션을 남기고, 처방 기간에는 '먹였어요', 평소에는 '산책했어요'를 바로 누를 수 있습니다. 인터넷이 없으면 휴대폰에 두었다가 올립니다.

## 화면

| 홈 | 기록하기 | 기록 탭 | 찾기 |
|:-:|:-:|:-:|:-:|
| <img src="docs/report/img/home.png" width="200" /> | <img src="docs/report/img/add.png" width="200" /> | <img src="docs/report/img/records.png" width="200" /> | <img src="docs/report/img/search.png" width="200" /> |
| **구토 기록** | **AI 분석 결과** | **기록 상세** | **비슷한 과거 기록** |
| <img src="docs/report/img/vomit_form.png" width="200" /> | <img src="docs/report/img/analysis.png" width="200" /> | <img src="docs/report/img/detail.png" width="200" /> | <img src="docs/report/img/similar.png" width="200" /> |
| **병원 · 약 기록** | **일상 기록** | **예방 일정** | **병원 제출용 요약** |
| <img src="docs/report/img/hospital.png" width="200" /> | <img src="docs/report/img/walk.png" width="200" /> | <img src="docs/report/img/prevention.png" width="200" /> | <img src="docs/report/img/summary.png" width="200" /> |

## AI는 이렇게 씁니다

```mermaid
flowchart LR
    A[📷 구토 사진] --> B[Qwen3-VL-8B<br/>특징 분석]
    B --> C{보호자가 확인 · 수정}
    C --> D[(Supabase)]
    A --> E[Qwen3-VL-Embedding-2B<br/>사진 벡터]
    E --> F[코사인 유사도<br/>+ 확인한 특징 보정]
    D --> F
    F --> G[비슷한 과거 기록 Top 3<br/>+ 그 무렵 있었던 일]
```

- **특징 분석** — 사진 한 장에서 네 항목을 뽑고, 보호자가 확인한 값만 저장합니다. 분석 중에는 서버가 보내는 단계에 맞춰 퍼센트로 보여 줍니다.
- **유사 검색** — 같은 반려견 · 같은 종류 · 더 이전의 사진 기록만 비교합니다. 점수는 정답 확률이 아니라 비교용입니다.
- **기록 찾기 도우미** — 모델은 질문을 검색 조건으로 바꾸고 찾은 기록만 보고 답합니다. **날짜와 횟수는 앱이 기록에서 직접 계산**하고, 기록과 맞지 않는 문장은 버립니다.
- **로컬 서버** — 모델은 Apple Silicon 맥에서 MLX 4비트로 실행합니다(기본 포트 `8766`). 서버가 꺼져 있어도 기록은 그대로 저장되고, 찾기는 낱말 검색으로 대신합니다.

> AI 결과는 진단이 아닌 참고 정보입니다. 증상이 계속되면 동물병원에 문의해 주세요.

## 기술 구성

| 영역 | 사용한 것 |
|---|---|
| 앱 | Flutter · Dart, `supabase_flutter`, `image_picker`, `flutter_local_notifications`, `share_plus`, `app_links` |
| 백엔드 | Supabase Auth · Postgres(RLS) · Storage(비공개 버킷) · Realtime |
| AI 서버 | Python, MLX, Qwen3-VL-8B(특징 분석), Qwen3-VL-Embedding-2B(유사 검색) |
| iOS 위젯 | WidgetKit · App Intents · App Group (iOS 17+) |
| 오프라인 | 못 올린 생활 기록 · 사진 · 일정은 기기에 보관했다가 자동으로 올림 |

## 실행하기

```bash
git clone https://github.com/pongyujin/geuttaedo-geuraetgae.git
cd geuttaedo-geuraetgae
flutter pub get
flutter run
```

다른 Supabase 프로젝트나 AI 서버를 쓰려면 실행할 때 지정합니다. AI 서버 주소는 앱의 **반려견 관리 → AI 서버 설정**에서도 바꿀 수 있습니다.

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://<project>.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key> \
  --dart-define=ANALYSIS_SERVER_URL=http://<mac-host>:8766
```

<details>
<summary><b>Supabase 준비</b></summary>

<br/>

`supabase/` 폴더의 SQL을 SQL Editor에서 차례로 실행합니다. 각 파일에 `_rollback.sql` 짝이 있으면 그것으로 되돌릴 수 있습니다.

1. `add_observation.sql` — AI 관찰 특징
2. `add_embedding.sql` — 사진 벡터
3. `add_life_records.sql` · `add_food_daily.sql` · `add_photos_prevention.sql` — 병원 · 컨디션 · 먹는 것 · 일상 · 사진 · 예방
4. `add_family.sql` · `add_realtime.sql` · `add_notice_reads.sql` — 가족 공유 · 실시간 · 알림 읽음
5. `add_medication.sql` · `add_dose_lock.sql` — 약 복용
6. `add_widget.sql` · `add_widget_walk.sql` — 홈 화면 위젯

비밀번호 찾기 링크를 쓰려면 Authentication → URL Configuration → Redirect URLs에 `geuttaedo://reset`을 추가합니다. `service_role` 키는 앱에 넣지 않습니다.

</details>

<details>
<summary><b>iOS 시뮬레이터 빌드</b></summary>

<br/>

`flutter build ios --simulator`가 칩 검사에서 실패할 때는 `ios/`에서 직접 빌드합니다.

```bash
cd ios
xcodebuild -workspace Runner.xcworkspace -scheme Runner -configuration Debug \
  -sdk iphonesimulator -derivedDataPath ../build/sim ARCHS=arm64 ONLY_ACTIVE_ARCH=YES build
```

</details>

<details>
<summary><b>테스트</b></summary>

<br/>

```bash
flutter analyze
flutter test
```

`test/`에 22개 파일 — 기록 저장 · 오프라인 보관과 동기화 · 가족 공유 · 약 복용 집계 · 찾기 도우미 답 검사 · 유사도 · 위젯 연결 · 화면 크기 렌더링 등을 검사합니다.

</details>

## 폴더 구조

```
lib/
├── app.dart                 # 경로 · 앱 생명주기
├── theme/app_theme.dart     # AppColors · AppType · RecordKind
├── components/              # 어두운 상단 틀, 하단바, 칩, 진행 화면, 타임라인 …
├── screens/                 # 홈 · 기록 · 찾기 · 프로필 등 21개 화면
├── state/                   # DemoStore(화면 상태), LifeBox(기기 보관)
├── services/                # Supabase · AI 서버 · 검색 · 리포트 · 알림 · 위젯 연결
└── models/                  # 기록 · 반려견 데이터
ios/GeuttaedoWidget/         # 홈 화면 위젯 (SwiftUI · App Intents)
supabase/                    # 테이블 · 권한 · 함수 SQL
design/prototype/            # 화면별 HTML 프로토타입
docs/report/                 # 작품 보고서
test/                        # 위젯 · 단위 테스트
```

## 디자인

| | |
|---|---|
| 주요색 | ![](https://img.shields.io/badge/-%23FD6B22-FD6B22) ![](https://img.shields.io/badge/-%231B1D21-1B1D21) ![](https://img.shields.io/badge/-%23FFF1E9-FFF1E9) |
| 기록 종류 | ![](https://img.shields.io/badge/건강%20이상-FF4D4D) ![](https://img.shields.io/badge/병원·약-3E8CFF) ![](https://img.shields.io/badge/먹는%20것-BA58FE) ![](https://img.shields.io/badge/일상-4EBF67) ![](https://img.shields.io/badge/메모-9A9DA3) |
| 글꼴 | DM Sans(영문 · 숫자) + Noto Sans KR |
| 화면 틀 | 어두운 상단 + 위 모서리 32px 흰 시트, 하단바 5칸(홈 · 기록 · + · 찾기 · 토리) |

- 입구는 가운데 **+** 하나, 매일 쓰는 건 한 번 탭, 선택 칸은 접어 두기, 사진은 원할 때만 펼치기
- 자세한 규칙은 [`DESIGN.md`](DESIGN.md), 화면 기준은 [`design/prototype/`](design/prototype)

## 라이선스

- **Noto Sans KR**, **DM Sans** — SIL Open Font License ([`assets/fonts/`](assets/fonts))
- **강아지 아이콘** — [Twemoji](https://github.com/twitter/twemoji), Copyright Twitter, Inc and other contributors, CC BY 4.0 ([`assets/images/LICENSE-GRAPHICS`](assets/images/LICENSE-GRAPHICS))

<br/>

<div align="center">
<sub>Made with 🧡 for 토리</sub>
</div>

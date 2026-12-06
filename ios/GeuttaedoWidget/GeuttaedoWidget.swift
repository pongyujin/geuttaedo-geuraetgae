import AppIntents
import SwiftUI
import WidgetKit

// 홈 화면 위젯 (design/prototype/Widgets.dc.html, 20 홈 화면 위젯)
// 작게: 표정 버튼 세 개(별로 · 보통 · 좋음). 남기면 한 줄로 접히고 그 자리에 '산책했어요'.
// 중간(나): 왼쪽 표정(남기면 고른 얼굴만) + 오른쪽 '필요한 것만' 칸(약 → 일정 → 산책 · 건강 이상).

// MARK: - 색

extension Color {
  init(hex: UInt32) {
    self.init(
      red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255)
  }
  static let ink = Color(hex: 0x1B1D21)
  static let sub = Color(hex: 0x76777A)
  static let primary = Color(hex: 0xFD6B22)
  static let primaryInk = Color(hex: 0xE0571A)
  static let success = Color(hex: 0x4EBF67)
  static let health = Color(hex: 0xFF4D4D)
  static let watch = Color(hex: 0x8A3FC4)
}

enum Mood: String, CaseIterable {
  case bad, okay, good // 왼쪽부터 별로 · 보통 · 좋음 (사용자 결정)
  var label: String { ["bad": "별로", "okay": "보통", "good": "좋음"][rawValue]! }
  var solid: Color { self == .good ? .primary : self == .okay ? .sub : .health }
  var tint: Color {
    self == .good ? Color(hex: 0xFFF1E9) : self == .okay ? Color(hex: 0xF4F4F4) : Color(hex: 0xFFEDED)
  }
}

// MARK: - 타임라인

struct Entry: TimelineEntry {
  let date: Date
  let snap: Snapshot?
  let today: Today?
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(date: Date(), snap: .sample, today: nil) }

  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    completion(Entry(date: Date(), snap: Shared.snapshot() ?? .sample, today: nil))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    Task {
      await Api.flushPending()
      let snap = Shared.snapshot()
      var today: Today?
      if let snap { today = await Api.today(pet: snap.pet.id, day: dayKey(Date())) }
      let now = Date()
      // 30분마다(아이폰이 정한 만큼) 다시 받고, 자정이 지나면 새 날로.
      // 약 먹일 시간 15분 전에도 다시 받아 본다(아이폰이 허락하는 만큼만).
      let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(86_400)).addingTimeInterval(60)
      var next = min(now.addingTimeInterval(30 * 60), midnight)
      if let soon = snap.flatMap({ nextDoseRefresh($0, after: now) }) { next = min(next, soon) }
      // 확인한 지 15분이 지나면 '먹였어요' 대신 '기록 확인'이 보이도록 그 시각의 화면도 넣어 둔다
      var entries = [Entry(date: now, snap: snap, today: today)]
      if let snap, let check = Shared.doseCheck(pet: snap.pet.id, day: dayKey(now)), check.at > 0 {
        let stale = Date(timeIntervalSince1970: check.at + doseFreshSeconds)
        if stale > now, stale < next { entries.append(Entry(date: stale, snap: snap, today: today)) }
      }
      completion(Timeline(entries: entries, policy: .after(next)))
    }
  }
}

/// 마지막 확인 뒤 이 시간이 지나면 '먹였어요' 대신 '기록 확인'을 먼저 보여준다
let doseFreshSeconds: TimeInterval = 15 * 60

/// 오늘 남은 처방 시간 15분 전 중 가장 가까운 때
func nextDoseRefresh(_ snap: Snapshot, after now: Date) -> Date? {
  let cal = Calendar.current
  var best: Date?
  for med in snap.meds {
    guard let start = parseDay(med.start) else { continue }
    let n = daysBetween(start, now)
    guard n >= 0, n < med.days else { continue }
    for t in med.times {
      let p = t.split(separator: ":").compactMap { Int($0) }
      guard p.count == 2,
            let at = cal.date(bySettingHour: p[0], minute: p[1], second: 0, of: now)?.addingTimeInterval(-15 * 60),
            at > now.addingTimeInterval(60) else { continue }
      best = min(best ?? at, at)
    }
  }
  return best
}

// MARK: - 화면에 그릴 것 계산

struct Model {
  /// 약 칸 아래 버튼: 먹였어요 · 기록 확인 · 기록됨 · (기록이 둘 이상) 앱에서 확인
  enum MedAction { case give, check, done, duplicate }

  enum Right {
    case med(name: String, slot: String, visit: String, dayText: String, note: String, warn: Bool, action: MedAction)
    case plan(title: String, dday: Int, dateText: String)
    case health
  }

  let petId: String
  let name: String
  let mood: Mood?
  let moodBy: String? // 가족이 남겼으면 이름
  let folded: Bool    // 컨디션을 남겨 접힌 모습
  let moodNote: String // 접힌 줄의 두 번째 줄: '나 · 오전 8:12', '엄마'
  let sub: String
  let subColor: Color
  let right: Right
  let walkCount: Int
  let lastWalk: Date?
  let walkMinutes: Int

  init(entry: Entry) {
    let snap = entry.snap ?? .sample
    let now = entry.date
    let day = dayKey(now)
    let today = entry.today
    petId = snap.pet.id
    name = snap.pet.name

    // 컨디션: 아직 못 올린 것 > 서버 > 위젯에서 방금 누른 것 > 앱이 적어 둔 것
    let local = Shared.localMood(pet: snap.pet.id, day: day)
    let pendingMood = Shared.pending().last {
      $0["type"] as? String == "mood" && $0["pet"] as? String == snap.pet.id && $0["day"] as? String == day
    }?["mood"] as? String
    var by: String?
    var raw: String?
    if let pendingMood {
      raw = pendingMood
    } else if let today {
      raw = today.mood
      if today.mood != nil, today.mood_by_me == false, today.family >= 2 {
        by = (today.mood_by?.isEmpty == false) ? today.mood_by : "가족"
      }
    } else if let local {
      raw = local.mood
    } else if snap.day == day {
      raw = snap.mood
      by = snap.moodBy
    }
    mood = raw.flatMap(Mood.init(rawValue:))
    moodBy = by
    folded = mood != nil && !Shared.isEditing(pet: snap.pet.id)
    if let by {
      moodNote = by
    } else if let local, local.mood == raw {
      moodNote = "나 · \(clockText(local.at))"
    } else {
      moodNote = "기록됨"
    }

    // 오늘 산책: 서버 + 위젯에서 방금 누른 것 (같은 id는 하나로)
    var walks: [String: Date] = [:]
    for w in today?.walks ?? [] { if let at = parseInstant(w.at) { walks[w.id] = at } }
    for w in Shared.localWalks(pet: snap.pet.id, day: day) where walks[w.id] == nil { walks[w.id] = w.at }
    walkCount = walks.count
    lastWalk = walks.values.max()
    walkMinutes = today?.walk_minutes ?? 30

    // 위 줄: 건강 이상 > 지켜보기 > 기록됨 > 안내
    if snap.day == day, let symptom = snap.symptom, !symptom.isEmpty {
      sub = "\(symptom) 기록돼 있어요"
      subColor = .health
    } else if let w = snap.watch, let start = parseDay(w.start), (0..<3).contains(daysBetween(start, now)) {
      sub = "\(w.label) \(daysBetween(start, now) + 1)일째"
      subColor = .watch
    } else if folded {
      sub = "" // 접힌 줄에 이미 보인다
      subColor = .sub
    } else if mood != nil {
      sub = "다시 고르면 바뀌어요"
      subColor = .sub
    } else {
      sub = "한 번 누르면 기록돼요"
      subColor = .sub
    }

    // 오른쪽 칸: 약 먹을 기간 → 3일 안 일정 → 건강 이상 기록하기
    // 복용 기록은 서버에서 마지막으로 확인한 것 + 위젯에서 누른 것(같은 id는 하나로).
    // 확인하지 못했으면 '기록 없음'으로 단정하지 않고, 마지막 확인 시각과 함께 보여준다.
    let check = Shared.doseCheck(pet: snap.pet.id, day: day)
    var serverIds: [String: Set<String>] = [:]
    var serverCount: [String: Int] = [:]
    for d in check?.doses ?? [] {
      let key = "\(d.visit_id)|\(d.slot)"
      serverCount[key, default: 0] += 1
      if let id = d.id { serverIds[key, default: []].insert(id) }
    }
    var localIds: [String: Set<String>] = [:]
    for d in Shared.localDoses(day: day) { localIds["\(d.visit)|\(d.slot)", default: []].insert(d.id) }
    func recordCount(_ key: String) -> Int {
      let server = serverCount[key] ?? 0
      let local = localIds[key] ?? []
      // 이전 서버(복용 기록에 id 없음)면 같은 기록을 두 번 세지 않도록 큰 쪽만
      if server > (serverIds[key]?.count ?? 0) { return max(server, local.count) }
      return server + local.subtracting(serverIds[key] ?? []).count
    }

    let activeMed = snap.meds.first { med in
      guard let start = parseDay(med.start) else { return false }
      let n = daysBetween(start, now)
      return n >= 0 && n < med.days
    }
    if let med = activeMed, let start = parseDay(med.start) {
      let dayText = "\(daysBetween(start, now) + 1)/\(med.days)일째"
      let times = med.times.sorted()
      let target = times.first { recordCount("\(med.visit)|\($0)") == 0 }
      let twice = times.last { recordCount("\(med.visit)|\($0)") > 1 }
      // 기록이 둘 이상인 시간은 다음 약 먹일 시간 한 시간 전까지 보여준다
      let targetAt = target.flatMap { slotDate($0, on: now) }
      if let twice, targetAt == nil || now < targetAt!.addingTimeInterval(-60 * 60) {
        let n = recordCount("\(med.visit)|\(twice)")
        right = .med(name: "\(med.name) · \(slotLabel(twice))", slot: twice, visit: med.visit, dayText: dayText,
                     note: "복용 기록 \(n)건\n실제로 두 번 먹였는지 가족과 확인해 주세요", warn: true, action: .duplicate)
      } else if let slot = target {
        let title = "\(med.name) · \(slotLabel(slot))"
        let checkedAt = (check?.at ?? 0) > 0 ? Date(timeIntervalSince1970: check!.at) : nil
        if let failed = check?.failedAt, failed > (check?.at ?? 0) {
          let why = check?.offline == true ? "인터넷 연결 없음" : "복용 기록을 확인하지 못했어요"
          right = .med(name: title, slot: slot, visit: med.visit, dayText: dayText,
                       note: "\(why)\n투약 전 가족에게 직접 확인해 주세요", warn: true, action: .give)
        } else if let checkedAt, now.timeIntervalSince(checkedAt) <= doseFreshSeconds {
          right = .med(name: title, slot: slot, visit: med.visit, dayText: dayText,
                       note: "\(clockText(checkedAt)) 확인 기준\n복용 기록 없음", warn: false, action: .give)
        } else {
          right = .med(name: title, slot: slot, visit: med.visit, dayText: dayText,
                       note: checkedAt.map { "\(clockText($0)) 확인 기준\n가족 기록을 다시 확인해 주세요" }
                         ?? "가족 기록을 아직 확인하지 않았어요",
                       warn: false, action: .check)
        }
      } else {
        right = .med(name: med.name, slot: "", visit: med.visit, dayText: dayText,
                     note: "오늘 약 모두 기록됨", warn: false, action: .done)
      }
    } else if let plan = snap.plans.compactMap({ p -> (String, Date)? in
      guard let d = parseDay(p.date) else { return nil }
      return (p.title, d)
    }).first(where: { (0...3).contains(daysBetween(now, $0.1)) }) {
      let f = DateFormatter()
      f.locale = Locale(identifier: "ko_KR")
      f.dateFormat = "M월 d일 EEEE"
      right = .plan(title: plan.0, dday: daysBetween(now, plan.1), dateText: f.string(from: plan.1))
    } else {
      right = .health
    }
  }
}

/// 오늘(now 날짜)의 처방 시간
func slotDate(_ slot: String, on now: Date) -> Date? {
  let p = slot.split(separator: ":").compactMap { Int($0) }
  guard p.count == 2 else { return nil }
  return Calendar.current.date(bySettingHour: p[0], minute: p[1], second: 0, of: now)
}

/// '19:00' → '오후 7:00'
func clockTextFor(_ slot: String) -> String {
  let p = slot.split(separator: ":").compactMap { Int($0) }
  guard p.count == 2 else { return slot }
  return "\(p[0] >= 12 ? "오후" : "오전") \(p[0] % 12 == 0 ? 12 : p[0] % 12):\(String(format: "%02d", p[1]))"
}

// MARK: - 표정

struct FaceShape: Shape {
  let mood: Mood
  func path(in rect: CGRect) -> Path {
    let s = rect.width / 24
    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
    var p = Path()
    // 눈
    p.move(to: pt(8.5, 9.5)); p.addLine(to: pt(8.51, 9.5))
    p.move(to: pt(15.5, 9.5)); p.addLine(to: pt(15.51, 9.5))
    // 입
    switch mood {
    case .good:
      p.move(to: pt(7.5, 13.5)); p.addQuadCurve(to: pt(16.5, 13.5), control: pt(12, 18.6))
    case .okay:
      p.move(to: pt(8.5, 15)); p.addLine(to: pt(15.5, 15))
    case .bad:
      p.move(to: pt(8, 16.5)); p.addQuadCurve(to: pt(16, 16.5), control: pt(12, 12.2))
    }
    return p
  }
}

struct FaceButton: View {
  let mood: Mood
  let picked: Mood?
  let pet: String
  let size: CGFloat
  var by: String?

  var body: some View {
    let on = picked == mood
    Button(intent: SetMoodIntent(pet: pet, mood: mood.rawValue)) {
      VStack(spacing: 5) {
        ZStack {
          Circle().fill(on ? mood.solid : mood.tint)
          if on { Circle().stroke(mood.solid, lineWidth: 2).padding(-4) }
          FaceShape(mood: mood)
            .stroke(on ? Color.white : mood.solid, style: StrokeStyle(lineWidth: 2.2 * size / 24 * 0.95, lineCap: .round, lineJoin: .round))
            .frame(width: size * 0.62, height: size * 0.62)
        }
        .frame(width: size, height: size)
        Text(on && by != nil ? "\(mood.label) · \(by!)" : mood.label)
          .font(.system(size: 12, weight: on ? .bold : .medium))
          .foregroundStyle(on ? mood.solid : Color.ink)
          .lineLimit(1)
          .minimumScaleFactor(0.8)
      }
      .frame(maxWidth: .infinity)
      .opacity(picked != nil && !on ? 0.4 : 1)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("오늘 컨디션 \(mood.label)\(on ? ", 기록됨" : "")")
  }
}

// MARK: - 화면

struct Header: View {
  let model: Model
  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 5) {
        Image(systemName: "pawprint.fill").font(.system(size: 12)).foregroundStyle(Color.primary)
        Text("\(model.name) 오늘").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.ink)
          .lineLimit(1)
      }
      if !model.sub.isEmpty {
        Text(model.sub).font(.system(size: 11, weight: model.subColor == .sub ? .regular : .medium))
          .foregroundStyle(model.subColor).lineLimit(1).minimumScaleFactor(0.85)
      }
    }
  }
}

struct MoodRow: View {
  let model: Model
  let size: CGFloat
  var body: some View {
    HStack(spacing: 6) {
      ForEach(Mood.allCases, id: \.self) { m in
        FaceButton(mood: m, picked: model.mood, pet: model.petId, size: size, by: model.moodBy)
      }
    }
  }
}

/// 고른 얼굴 하나 (꽉 찬 색)
struct PickedFace: View {
  let mood: Mood
  let size: CGFloat
  var body: some View {
    ZStack {
      Circle().fill(mood.solid)
      FaceShape(mood: mood)
        .stroke(Color.white, style: StrokeStyle(lineWidth: 2.2 * size / 24 * 0.95, lineCap: .round, lineJoin: .round))
        .frame(width: size * 0.62, height: size * 0.62)
    }
    .frame(width: size, height: size)
  }
}

/// 접힌 컨디션: 한 줄 (작게)
struct FoldLine: View {
  let model: Model
  var body: some View {
    if let mood = model.mood {
      Button(intent: EditMoodIntent(pet: model.petId)) {
        HStack(spacing: 8) {
          PickedFace(mood: mood, size: 28)
          VStack(alignment: .leading, spacing: 0) {
            Text(mood.label).font(.system(size: 13, weight: .bold)).foregroundStyle(mood.solid)
            Text(model.moodNote).font(.system(size: 11)).foregroundStyle(Color.sub).lineLimit(1)
              .minimumScaleFactor(0.8)
          }
          Spacer(minLength: 2)
          Text("바꾸기").font(.system(size: 11)).underline().foregroundStyle(Color.sub)
        }
      }
      .buttonStyle(.plain)
      .accessibilityLabel("오늘 컨디션 \(mood.label), 바꾸기")
    }
  }
}

/// 접힌 컨디션: 고른 얼굴만 크게 (중간)
struct FoldBig: View {
  let model: Model
  var body: some View {
    if let mood = model.mood {
      Button(intent: EditMoodIntent(pet: model.petId)) {
        VStack(spacing: 5) {
          PickedFace(mood: mood, size: 50)
          (Text(mood.label).foregroundStyle(mood.solid).bold()
            + Text(" · \(model.moodNote)").foregroundStyle(Color.sub))
            .font(.system(size: 13)).lineLimit(1).minimumScaleFactor(0.8)
          Text("바꾸기").font(.system(size: 11)).underline().foregroundStyle(Color.sub)
        }
        .frame(maxWidth: .infinity)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("오늘 컨디션 \(mood.label), 바꾸기")
    }
  }
}

/// '산책했어요': 누르면 바로 저장
struct WalkButton: View {
  let model: Model
  var body: some View {
    Button(intent: AddWalkIntent(pet: model.petId)) {
      HStack(spacing: 9) {
        ZStack {
          Circle().fill(.white).frame(width: 30, height: 30)
          Image(systemName: "figure.walk").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.success)
        }
        VStack(alignment: .leading, spacing: 1) {
          Text("산책했어요").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.ink)
          if let last = model.lastWalk {
            Label("\(model.walkCount)번 · \(clockText(last))", systemImage: "checkmark")
              .font(.system(size: 11, weight: .medium)).foregroundStyle(Color(hex: 0x2F8F45))
              .labelStyle(TightLabel()).lineLimit(1).minimumScaleFactor(0.8)
          } else {
            Text("\(model.walkMinutes)분으로 기록").font(.system(size: 11)).foregroundStyle(Color.sub)
          }
        }
        Spacer(minLength: 0)
      }
      .padding(.horizontal, 10)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xE9F7EC)))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(model.walkCount > 0 ? "산책했어요, 오늘 \(model.walkCount)번 기록됨" : "산책했어요")
  }
}

struct TightLabel: LabelStyle {
  func makeBody(configuration: Configuration) -> some View {
    HStack(spacing: 3) {
      configuration.icon.font(.system(size: 9, weight: .heavy))
      configuration.title
    }
  }
}

struct SmallView: View {
  let model: Model
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Header(model: model)
      Spacer(minLength: 6)
      if model.folded {
        FoldLine(model: model)
        WalkButton(model: model).frame(height: 50).padding(.top, 10)
      } else {
        MoodRow(model: model, size: 42)
      }
      Spacer(minLength: 0)
    }
  }
}

struct RightCard: View {
  let model: Model
  var body: some View {
    switch model.right {
    case let .med(name, slot, visit, dayText, note, warn, action):
      VStack(alignment: .leading, spacing: 2) {
        HStack {
          Text("오늘의 약").font(.system(size: 11, weight: .bold))
          Spacer()
          Text(dayText).font(.system(size: 11, weight: .bold))
        }
        .foregroundStyle(Color(hex: 0x3E8CFF))
        Text(name).font(.system(size: 15, weight: .bold))
          .foregroundStyle(Color.ink).lineLimit(1).minimumScaleFactor(0.8).padding(.top, 2)
        Text(note).font(.system(size: 11)).foregroundStyle(warn ? Color.primaryInk : Color.sub)
          .lineLimit(2).minimumScaleFactor(0.8).fixedSize(horizontal: false, vertical: true)
        Spacer(minLength: 4)
        switch action {
        case .done:
          Label("기록됨", systemImage: "checkmark")
            .font(.system(size: 13, weight: .bold)).foregroundStyle(Color.success)
            .frame(maxWidth: .infinity, minHeight: 34)
        case .duplicate:
          // 카드를 누르면 앱 홈(오늘의 약)이 열린다: 잘못 누른 기록은 거기서 지운다
          Text("앱에서 확인").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.primaryInk)
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
        case .check:
          Button(intent: CheckDosesIntent(pet: model.petId)) {
            Label("기록 확인", systemImage: "arrow.clockwise").font(.system(size: 13, weight: .bold))
              .foregroundStyle(Color(hex: 0x3E8CFF))
              .frame(maxWidth: .infinity, minHeight: 34)
              .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
          }
          .buttonStyle(.plain)
        case .give:
          Button(intent: GiveDoseIntent(pet: model.petId, visit: visit, slot: slot)) {
            Text("먹였어요").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
              .frame(maxWidth: .infinity, minHeight: 34)
              .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary))
          }
          .buttonStyle(.plain)
        }
      }
      .padding(12)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0xEAF2FF)))

    case let .plan(title, dday, dateText):
      VStack(alignment: .leading, spacing: 2) {
        Text("다가오는 일정").font(.system(size: 11, weight: .bold)).foregroundStyle(Color.primaryInk)
        Text(title).font(.system(size: 15, weight: .bold)).foregroundStyle(Color.ink).lineLimit(1)
          .minimumScaleFactor(0.8).padding(.top, 2)
        Text(dday == 0 ? "오늘" : "D-\(dday)").font(.system(size: 22, weight: .bold))
          .foregroundStyle(Color.primaryInk)
        Spacer(minLength: 0)
        Text(dateText).font(.system(size: 11)).foregroundStyle(Color.sub)
      }
      .padding(12)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .background(RoundedRectangle(cornerRadius: 16).fill(Color(hex: 0xFFF1E9)))

    case .health:
      // 평소: 산책 · 건강 이상 두 칸 (중간 '나')
      VStack(spacing: 8) {
        WalkButton(model: model)
        Link(destination: URL(string: "geuttaedo://record/health")!) {
          HStack(spacing: 9) {
            ZStack {
              Circle().fill(.white).frame(width: 30, height: 30)
              Image(systemName: "waveform.path.ecg").font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.health)
            }
            VStack(alignment: .leading, spacing: 1) {
              Text("건강 이상").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.ink)
              Text("앱에서 기록").font(.system(size: 11)).foregroundStyle(Color.sub)
            }
            Spacer(minLength: 0)
          }
          .padding(.horizontal, 10)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0xFFEDED)))
        }
      }
    }
  }
}

struct MediumView: View {
  let model: Model
  var body: some View {
    HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 0) {
        Header(model: model)
        Spacer(minLength: 6)
        if model.folded {
          FoldBig(model: model)
        } else {
          MoodRow(model: model, size: 42)
        }
        Spacer(minLength: 0)
      }
      .frame(width: 168)
      RightCard(model: model)
    }
  }
}

struct SignedOutView: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Image(systemName: "pawprint.fill").foregroundStyle(Color.primary)
      Text("그때도 그랬개 앱에서 로그인하면 여기서 바로 기록할 수 있어요")
        .font(.system(size: 13, weight: .medium)).foregroundStyle(Color.ink)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }
}

struct ConditionWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: Entry
  var body: some View {
    Group {
      if entry.snap == nil {
        SignedOutView()
      } else if family == .systemMedium {
        MediumView(model: Model(entry: entry))
      } else {
        SmallView(model: Model(entry: entry))
      }
    }
    .containerBackground(Color.white, for: .widget)
    .widgetURL(URL(string: "geuttaedo://home"))
  }
}

struct ConditionWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "ConditionWidget", provider: Provider()) { entry in
      ConditionWidgetView(entry: entry)
    }
    .configurationDisplayName("오늘 컨디션")
    .description("앱을 열지 않고 오늘 컨디션 · 산책을 남겨요. 중간 크기는 약 · 일정 · 건강 이상 기록도 보여요.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

@main
struct GeuttaedoWidgetBundle: WidgetBundle {
  var body: some Widget {
    ConditionWidget()
  }
}

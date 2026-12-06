import Foundation
import WidgetKit

/// 앱과 위젯이 함께 쓰는 곳 (Runner와 GeuttaedoWidget 모두 이 App Group을 켜야 한다)
let appGroup = "group.com.geuttaedo.geuttaedoGeuraetgae"

/// 앱이 적어 두는 위젯용 스냅샷 (lib/services/widget_bridge.dart 의 snapshot)
struct Snapshot: Codable {
  struct Pet: Codable { let id: String; let name: String }
  struct Watch: Codable { let label: String; let start: String }
  struct Med: Codable {
    let visit: String
    let name: String
    let start: String
    let days: Int
    let times: [String]
  }
  struct Plan: Codable { let title: String; let date: String }

  let pet: Pet
  let day: String
  let mood: String?
  let moodBy: String?
  let symptom: String?
  let watch: Watch?
  let meds: [Med]
  let plans: [Plan]
  let token: String?
  let url: String?
  let key: String?

  /// 위젯 고르기 화면에서 보이는 예시
  static let sample = Snapshot(
    pet: Pet(id: "", name: "토리"), day: dayKey(Date()), mood: nil, moodBy: nil,
    symptom: nil, watch: nil,
    meds: [Med(visit: "", name: "위장약", start: dayKey(Date()), days: 5, times: ["08:00", "19:00"])],
    plans: [], token: nil, url: nil, key: nil)
}

/// 서버의 오늘 상태 (supabase/add_widget.sql 의 widget_today)
struct Today: Decodable {
  struct Dose: Codable {
    let id: String?         // add_dose_lock.sql 부터
    let visit_id: String
    let slot: String
    let given_at: String?
    let by_me: Bool?
    let by: String?
  }
  struct Walk: Decodable {
    let id: String
    let at: String
    let by_me: Bool?
    let by: String?
  }
  let family: Int
  let mood: String?
  let mood_by_me: Bool?
  let mood_by: String?
  let doses: [Dose]
  let walks: [Walk]?       // add_widget_walk.sql
  let walk_minutes: Int?
}

/// 서버 시간 '2026-12-04T09:12:00.123+00:00'
func parseInstant(_ text: String) -> Date? {
  let f = ISO8601DateFormatter()
  f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
  if let d = f.date(from: text) { return d }
  f.formatOptions = [.withInternetDateTime]
  return f.date(from: text)
}

func instantText(_ date: Date) -> String {
  let f = ISO8601DateFormatter()
  f.formatOptions = [.withInternetDateTime]
  return f.string(from: date)
}

private let dayFormatter: DateFormatter = {
  let f = DateFormatter()
  f.calendar = Calendar(identifier: .gregorian)
  f.locale = Locale(identifier: "en_US_POSIX")
  f.timeZone = .current
  f.dateFormat = "yyyy-MM-dd"
  return f
}()

func dayKey(_ date: Date) -> String { dayFormatter.string(from: date) }
func parseDay(_ text: String) -> Date? { dayFormatter.date(from: String(text.prefix(10))) }

/// 날짜 차이 (오늘 기준, 날짜만)
func daysBetween(_ from: Date, _ to: Date) -> Int {
  let cal = Calendar.current
  return cal.dateComponents([.day], from: cal.startOfDay(for: from), to: cal.startOfDay(for: to)).day ?? 0
}

/// "오전 8:12"
func clockText(_ date: Date) -> String {
  let cal = Calendar.current
  let h = cal.component(.hour, from: date)
  let m = cal.component(.minute, from: date)
  return "\(h >= 12 ? "오후" : "오전") \(h % 12 == 0 ? 12 : h % 12):\(String(format: "%02d", m))"
}

/// '08:00' → '아침', 그 밖에는 '오후 3:00' (lib/models/life_record.dart 의 slotLabel)
func slotLabel(_ slot: String) -> String {
  let presets = ["08:00": "아침", "13:00": "점심", "19:00": "저녁", "22:00": "자기 전"]
  if let named = presets[slot] { return named }
  let p = slot.split(separator: ":").compactMap { Int($0) }
  guard p.count == 2 else { return slot }
  return "\(p[0] >= 12 ? "오후" : "오전") \(p[0] % 12 == 0 ? 12 : p[0] % 12):\(String(format: "%02d", p[1]))"
}

/// App Group 읽고 쓰기
enum Shared {
  static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

  static func snapshot() -> Snapshot? {
    guard let text = defaults?.string(forKey: "snapshot"), let data = text.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(Snapshot.self, from: data)
  }

  // ── 위젯에서 방금 누른 것 (서버에서 다시 받기 전에 바로 보여주기) ──
  static func setLocalMood(pet: String, day: String, mood: String) {
    defaults?.set(["pet": pet, "day": day, "mood": mood, "at": Date().timeIntervalSince1970], forKey: "localMood")
  }

  static func localMood(pet: String, day: String) -> (mood: String, at: Date)? {
    guard let d = defaults?.dictionary(forKey: "localMood"),
          d["pet"] as? String == pet, d["day"] as? String == day,
          let mood = d["mood"] as? String, let at = d["at"] as? Double else { return nil }
    return (mood, Date(timeIntervalSince1970: at))
  }

  /// 위젯에서 누른 복용 기록 (날짜|처방|시간|id). 서버 기록과 id로 합친다.
  static func addLocalDose(visit: String, day: String, slot: String, id: String) {
    var list = defaults?.stringArray(forKey: "localDoses") ?? []
    list = list.filter { $0.hasPrefix("\(dayKey(Date()))|") } // 지난 날 것은 버린다
    list.append("\(day)|\(visit)|\(slot)|\(id)")
    defaults?.set(list, forKey: "localDoses")
  }

  static func localDoses(day: String) -> [(visit: String, slot: String, id: String)] {
    (defaults?.stringArray(forKey: "localDoses") ?? []).compactMap {
      let p = $0.split(separator: "|").map(String.init)
      guard p.count >= 3, p[0] == day else { return nil }
      return (p[1], p[2], p.count == 4 ? p[3] : "\(p[1])|\(p[2])")
    }
  }

  // ── 서버에서 마지막으로 확인한 복용 기록 ──
  // 확인하지 못했을 때 기록이 '없는 것'처럼 보이지 않도록, 마지막으로 받은 기록과 그 시각을 둔다.
  struct DoseCheck: Codable {
    let pet: String
    let day: String
    var at: Double            // 서버에서 받은 때
    var doses: [Today.Dose]
    var failedAt: Double?     // 그 뒤에 확인하지 못한 때
    var offline: Bool?        // 그때 인터넷 연결이 없었는지
  }

  static func doseCheck(pet: String, day: String) -> DoseCheck? {
    guard let data = defaults?.data(forKey: "doseCheck"),
          let c = try? JSONDecoder().decode(DoseCheck.self, from: data),
          c.pet == pet, c.day == day else { return nil }
    return c
  }

  private static func putDoseCheck(_ c: DoseCheck) {
    if let data = try? JSONEncoder().encode(c) { defaults?.set(data, forKey: "doseCheck") }
  }

  /// 오늘 기록 전체를 받았다
  static func setDoseCheck(pet: String, day: String, doses: [Today.Dose]) {
    putDoseCheck(DoseCheck(pet: pet, day: day, at: Date().timeIntervalSince1970, doses: doses))
  }

  /// '먹였어요' 뒤 그 시간의 기록만 받았다 (다른 시간 기록과 확인 시각은 그대로)
  static func setSlotDoses(pet: String, day: String, visit: String, slot: String, doses: [Today.Dose]) {
    var c = doseCheck(pet: pet, day: day) ?? DoseCheck(pet: pet, day: day, at: 0, doses: [])
    c.doses = c.doses.filter { !($0.visit_id == visit && $0.slot == slot) } + doses
    putDoseCheck(c)
  }

  static func setDoseFailure(pet: String, day: String, offline: Bool) {
    var c = doseCheck(pet: pet, day: day) ?? DoseCheck(pet: pet, day: day, at: 0, doses: [])
    c.failedAt = Date().timeIntervalSince1970
    c.offline = offline
    putDoseCheck(c)
  }

  // 접힌 표정을 '바꾸기'로 다시 펼친 상태 (30분 지나면 다시 접힌다)
  static func setEditing(pet: String, _ on: Bool) {
    if on {
      defaults?.set(["pet": pet, "at": Date().timeIntervalSince1970], forKey: "editingMood")
    } else {
      defaults?.removeObject(forKey: "editingMood")
    }
  }

  static func isEditing(pet: String) -> Bool {
    guard let d = defaults?.dictionary(forKey: "editingMood"), d["pet"] as? String == pet,
          let at = d["at"] as? Double else { return false }
    return Date().timeIntervalSince1970 - at < 30 * 60
  }

  // 위젯에서 누른 산책 (id|시각), 오늘 것만 남긴다
  static func addLocalWalk(pet: String, id: String, at: Date) {
    var list = defaults?.stringArray(forKey: "localWalks") ?? []
    list = list.filter {
      let p = $0.split(separator: "|")
      return p.count == 3 && Calendar.current.isDateInToday(Date(timeIntervalSince1970: Double(p[2]) ?? 0))
    }
    list.append("\(pet)|\(id)|\(at.timeIntervalSince1970)")
    defaults?.set(list, forKey: "localWalks")
  }

  static func localWalks(pet: String, day: String) -> [(id: String, at: Date)] {
    (defaults?.stringArray(forKey: "localWalks") ?? []).compactMap {
      let p = $0.split(separator: "|").map(String.init)
      guard p.count == 3, p[0] == pet, let t = Double(p[2]) else { return nil }
      let at = Date(timeIntervalSince1970: t)
      return dayKey(at) == day ? (p[1], at) : nil
    }
  }

  // ── 서버에 못 올린 것 (앱을 열거나 위젯이 다시 그려질 때 올린다) ──
  static func pending() -> [[String: Any]] {
    guard let text = defaults?.string(forKey: "pending"), let data = text.data(using: .utf8),
          let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
    return list
  }

  static func setPending(_ list: [[String: Any]]) {
    if list.isEmpty { defaults?.removeObject(forKey: "pending"); return }
    if let data = try? JSONSerialization.data(withJSONObject: list) {
      defaults?.set(String(data: data, encoding: .utf8), forKey: "pending")
    }
  }

  static func appendPending(_ item: [String: Any]) { setPending(pending() + [item]) }
}

/// 서버 함수 부르기: 공개 키 + 위젯 열쇠 (앱 로그인 토큰은 쓰지 않는다)
enum Api {
  enum Failure: Error { case noConfig, http(Int) }

  /// 인터넷 연결 문제인지 (서버가 거절한 것과 구분)
  static func isOffline(_ error: Error) -> Bool { error is URLError }

  @discardableResult
  static func call(_ function: String, _ params: [String: Any]) async throws -> Data {
    guard let snap = Shared.snapshot(), let base = snap.url, let key = snap.key, let token = snap.token,
          let url = URL(string: "\(base)/rest/v1/rpc/\(function)") else { throw Failure.noConfig }
    var request = URLRequest(url: url, timeoutInterval: 10)
    request.httpMethod = "POST"
    request.setValue(key, forHTTPHeaderField: "apikey")
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    var body = params
    body["p_token"] = token
    request.httpBody = try JSONSerialization.data(withJSONObject: body)
    let (data, response) = try await URLSession.shared.data(for: request)
    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard (200..<300).contains(status) else { throw Failure.http(status) }
    return data
  }

  /// 오늘 상태. 받으면 복용 기록과 받은 시각을, 못 받으면 못 받은 때를 남긴다.
  static func today(pet: String, day: String) async -> Today? {
    do {
      let data = try await call("widget_today", [
        "p_pet": pet, "p_day": day, "p_tz": TimeZone.current.identifier,
      ])
      let today = try JSONDecoder().decode(Today.self, from: data)
      Shared.setDoseCheck(pet: pet, day: day, doses: today.doses)
      return today
    } catch {
      Shared.setDoseFailure(pet: pet, day: day, offline: isOffline(error))
      return nil
    }
  }

  /// '먹였어요': 저장하고 그 시간의 복용 기록 전부를 받는다 (add_dose_lock.sql).
  /// 이미 가족이 남겼어도 저장한다. 돌려받은 기록이 둘 이상이면 위젯이 '복용 기록 2건'을 보여준다.
  struct DoseResult: Decodable { let doses: [Today.Dose] }

  static func giveDose(pet: String, visit: String, day: String, slot: String, id: String) async throws {
    let data = try await call("widget_give_dose", [
      "p_pet": pet, "p_visit": visit, "p_day": day, "p_slot": slot, "p_id": id,
    ])
    // 이전 서버 함수(돌려주는 값 없음)면 그냥 넘어간다: 다음 확인 때 받는다
    if let r = try? JSONDecoder().decode(DoseResult.self, from: data) {
      Shared.setSlotDoses(pet: pet, day: day, visit: visit, slot: slot, doses: r.doses)
    }
  }

  /// 못 올린 것을 다시 올려 본다 (같은 복용 기록은 id가 같아 두 번 들어가지 않는다)
  static func flushPending() async {
    var failed: [[String: Any]] = []
    for item in Shared.pending() {
      // 앱(widget_bridge.dart flushPending)과 같은 모양:
      // type, pet, day, mood | visit, slot, id | (walk) at, id
      let type = item["type"] as? String
      var params: [String: Any] = ["p_pet": item["pet"] ?? ""]
      let function: String
      switch type {
      case "dose":
        function = "widget_give_dose"
        params["p_day"] = item["day"] ?? ""
        params["p_visit"] = item["visit"] ?? ""
        params["p_slot"] = item["slot"] ?? ""
        params["p_id"] = item["id"] ?? ""
      case "walk":
        function = "widget_add_walk"
        params["p_at"] = item["at"] ?? ""
        params["p_id"] = item["id"] ?? ""
      default:
        function = "widget_set_mood"
        params["p_day"] = item["day"] ?? ""
        params["p_mood"] = item["mood"] ?? ""
      }
      do {
        try await call(function, params)
      } catch {
        failed.append(item)
      }
    }
    Shared.setPending(failed)
  }
}

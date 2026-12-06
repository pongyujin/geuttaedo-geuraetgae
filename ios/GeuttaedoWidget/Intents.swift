import AppIntents
import Foundation
import WidgetKit

/// 위젯의 표정 버튼: 앱을 열지 않고 오늘 컨디션을 저장한다
struct SetMoodIntent: AppIntent {
  static let title: LocalizedStringResource = "오늘 컨디션 남기기"
  static let isDiscoverable: Bool = false

  @Parameter(title: "반려견") var pet: String
  @Parameter(title: "컨디션") var mood: String

  init() {}
  init(pet: String, mood: String) {
    self.pet = pet
    self.mood = mood
  }

  func perform() async throws -> some IntentResult {
    let day = dayKey(Date())
    Shared.setLocalMood(pet: pet, day: day, mood: mood) // 바로 보이게
    Shared.setEditing(pet: pet, false) // 고르면 다시 접힌다
    do {
      try await Api.call("widget_set_mood", ["p_pet": pet, "p_day": day, "p_mood": mood])
    } catch {
      // 인터넷이 없으면 쌓아 두었다가 다음에 올린다
      Shared.appendPending(["type": "mood", "pet": pet, "day": day, "mood": mood])
    }
    return .result()
  }
}

/// 위젯의 '먹였어요': 처방 기간의 다음 약
struct GiveDoseIntent: AppIntent {
  static let title: LocalizedStringResource = "약 먹였어요"
  static let isDiscoverable: Bool = false

  @Parameter(title: "반려견") var pet: String
  @Parameter(title: "병원 기록") var visit: String
  @Parameter(title: "시간") var slot: String

  init() {}
  init(pet: String, visit: String, slot: String) {
    self.pet = pet
    self.visit = visit
    self.slot = slot
  }

  func perform() async throws -> some IntentResult {
    let day = dayKey(Date())
    let id = UUID().uuidString.lowercased()
    Shared.addLocalDose(visit: visit, day: day, slot: slot, id: id)
    do {
      try await Api.giveDose(pet: pet, visit: visit, day: day, slot: slot, id: id)
    } catch {
      Shared.appendPending(["type": "dose", "pet": pet, "visit": visit, "day": day, "slot": slot, "id": id])
    }
    return .result()
  }
}


/// 약 칸의 '기록 확인': 서버에서 오늘 복용 기록을 다시 받는다 (저장하는 것은 없다)
struct CheckDosesIntent: AppIntent {
  static let title: LocalizedStringResource = "복용 기록 확인"
  static let isDiscoverable: Bool = false

  @Parameter(title: "반려견") var pet: String

  init() {}
  init(pet: String) { self.pet = pet }

  func perform() async throws -> some IntentResult {
    _ = await Api.today(pet: pet, day: dayKey(Date()))
    return .result()
  }
}

/// 접힌 컨디션의 '바꾸기': 세 얼굴을 다시 펼친다 (서버에는 아무것도 보내지 않는다)
struct EditMoodIntent: AppIntent {
  static let title: LocalizedStringResource = "컨디션 바꾸기"
  static let isDiscoverable: Bool = false

  @Parameter(title: "반려견") var pet: String

  init() {}
  init(pet: String) { self.pet = pet }

  func perform() async throws -> some IntentResult {
    Shared.setEditing(pet: pet, true)
    return .result()
  }
}

/// 위젯의 '산책했어요': 지난 산책 시간(없으면 30분)으로 바로 남긴다
struct AddWalkIntent: AppIntent {
  static let title: LocalizedStringResource = "산책했어요"
  static let isDiscoverable: Bool = false

  @Parameter(title: "반려견") var pet: String

  init() {}
  init(pet: String) { self.pet = pet }

  func perform() async throws -> some IntentResult {
    let id = UUID().uuidString.lowercased()
    let now = Date()
    Shared.addLocalWalk(pet: pet, id: id, at: now)
    do {
      try await Api.call("widget_add_walk", ["p_pet": pet, "p_at": instantText(now), "p_id": id])
    } catch {
      Shared.appendPending(["type": "walk", "pet": pet, "day": dayKey(now), "at": instantText(now), "id": id])
    }
    return .result()
  }
}

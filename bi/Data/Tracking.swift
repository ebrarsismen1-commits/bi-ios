import Foundation

// Meals, workouts and guided sessions. Calorie numbers here are rough estimates for display,
// not nutrition or medical data.

nonisolated enum MealKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case kahvalti, ogle, aksam, ara

    var id: String { rawValue }

    var title: String {
        switch self {
        case .kahvalti: "Kahvaltı"
        case .ogle: "Öğle"
        case .aksam: "Akşam"
        case .ara: "Ara öğün"
        }
    }

    /// The meal a person is most likely logging at this hour of the day.
    static func likely(atHour hour: Int) -> MealKind {
        switch hour {
        case 5..<11: .kahvalti
        case 11..<16: .ogle
        case 18..<23: .aksam
        default: .ara
        }
    }

    static func likely(at date: Date, calendar: Calendar = .current) -> MealKind {
        likely(atHour: calendar.component(.hour, from: date))
    }
}

nonisolated struct Meal: Codable, Identifiable, Equatable, Sendable {
    var id: String = UUID().uuidString
    var kind: MealKind
    var title: String
    /// Nil when the person logged the meal without calories.
    var kcal: Int?
}

nonisolated struct Food: Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let portion: String
    let kcal: Int
}

nonisolated enum Tempo: String, Codable, CaseIterable, Identifiable, Sendable {
    case hafif, orta, yogun

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hafif: "Hafif"
        case .orta: "Orta"
        case .yogun: "Yoğun"
        }
    }

    var factor: Double {
        switch self {
        case .hafif: 0.8
        case .orta: 1.0
        case .yogun: 1.3
        }
    }
}

nonisolated enum WorkoutKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case yuruyus, kosu, pilates, yoga, agirlik, dans

    var id: String { rawValue }

    var title: String {
        switch self {
        case .yuruyus: "Yürüyüş"
        case .kosu: "Koşu"
        case .pilates: "Pilates"
        case .yoga: "Yoga"
        case .agirlik: "Ağırlık"
        case .dans: "Dans"
        }
    }

    /// Rough calories per minute at a medium tempo.
    var kcalPerMinute: Double {
        switch self {
        case .yuruyus: 4
        case .kosu: 10
        case .pilates: 5
        case .yoga: 3
        case .agirlik: 6
        case .dans: 6
        }
    }

    func estimate(minutes: Int, tempo: Tempo) -> Int {
        Int((kcalPerMinute * tempo.factor * Double(minutes)).rounded())
    }
}

nonisolated struct Workout: Codable, Identifiable, Equatable, Sendable {
    var id: String = UUID().uuidString
    var kind: WorkoutKind
    var minutes: Int
    var tempo: Tempo
    var kcal: Int
}

/// Which way the breath goes during a step; the circle grows and shrinks with it.
nonisolated enum BreathPhase: Hashable, Sendable {
    case inhale, exhale, still

    /// How large the breathing circle is during this phase.
    var scale: Double {
        switch self {
        case .inhale: 1
        case .exhale: 0.6
        case .still: 0.8
        }
    }
}

nonisolated struct SessionStep: Hashable, Sendable {
    let text: String
    let seconds: Int
    var phase: BreathPhase = .still
    /// A short cue shown under the step, such as how to keep the back safe.
    var detail: String? = nil
}

/// A guided session: `intro` plays once, then `steps` repeat until `totalSeconds` have passed.
/// Without a total, the session plays every step once.
nonisolated struct GuidedSession: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let intro: [SessionStep]
    let steps: [SessionStep]
    let totalSeconds: Int
    /// The habit that finishing this session counts as done.
    let habitID: String?
    /// Shown before the session starts, beside the general safety note.
    let note: String?

    init(id: String, title: String, subtitle: String, intro: [SessionStep] = [], steps: [SessionStep],
         totalSeconds: Int? = nil, habitID: String? = nil, note: String? = nil) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.intro = intro
        self.steps = steps
        self.totalSeconds = totalSeconds ?? (intro + steps).reduce(0) { $0 + $1.seconds }
        self.habitID = habitID
        self.note = note
    }

    /// The step being played `elapsed` seconds in, numbered across the intro and the steps.
    func step(at elapsed: Int) -> (index: Int, step: SessionStep)? {
        var position = max(elapsed, 0)
        for (index, step) in intro.enumerated() {
            if position < step.seconds { return (index, step) }
            position -= step.seconds
        }
        let cycle = steps.reduce(0) { $0 + $1.seconds }
        guard cycle > 0 else { return intro.last.map { (intro.count - 1, $0) } }
        position %= cycle
        for (index, step) in steps.enumerated() {
            if position < step.seconds { return (intro.count + index, step) }
            position -= step.seconds
        }
        return nil
    }

    /// Said before every session.
    static let safetyNote = "Rahat bir yerde ol. Başın döner ya da nefesin daralırsa dur, normal nefesine dön. Hiçbir hareket acı vermemeli."
}

nonisolated extension Catalog {
    static let foods = [
        Food(name: "Menemen", portion: "1 porsiyon", kcal: 250),
        Food(name: "Haşlanmış yumurta", portion: "1 adet", kcal: 75),
        Food(name: "Tam buğday ekmeği", portion: "1 dilim", kcal: 70),
        Food(name: "Simit", portion: "1 adet", kcal: 320),
        Food(name: "Beyaz peynir", portion: "1 dilim (30 g)", kcal: 80),
        Food(name: "Zeytin", portion: "5 adet", kcal: 40),
        Food(name: "Yulaf", portion: "3 yemek kaşığı (30 g)", kcal: 115),
        Food(name: "Mercimek çorbası", portion: "1 kase (~250 ml)", kcal: 180),
        Food(name: "Izgara tavuk", portion: "120 g", kcal: 200),
        Food(name: "Izgara köfte", portion: "4 adet (~120 g)", kcal: 280),
        Food(name: "Pilav", portion: "1 porsiyon (~150 g)", kcal: 240),
        Food(name: "Bulgur pilavı", portion: "1 porsiyon (~150 g)", kcal: 200),
        Food(name: "Tam buğday makarna", portion: "1 porsiyon (~150 g pişmiş)", kcal: 210),
        Food(name: "Zeytinyağlı fasulye", portion: "1 porsiyon (~200 g)", kcal: 180),
        Food(name: "Kuru fasulye", portion: "1 porsiyon (~200 g)", kcal: 250),
        Food(name: "Nohut yemeği", portion: "1 porsiyon (~200 g)", kcal: 260),
        Food(name: "Mevsim salata", portion: "1 tabak, 1 tatlı kaşığı zeytinyağı", kcal: 80),
        Food(name: "Domates salatalık", portion: "1 tabak", kcal: 30),
        Food(name: "Cacık", portion: "1 kase", kcal: 90),
        Food(name: "Yoğurt", portion: "1 kase (~200 g)", kcal: 120),
        Food(name: "Ayran", portion: "1 bardak (200 ml)", kcal: 75),
        Food(name: "Elma", portion: "1 adet", kcal: 80),
        Food(name: "Muz", portion: "1 orta boy", kcal: 100),
        Food(name: "Ceviz", portion: "1 avuç (~30 g)", kcal: 190),
        Food(name: "Türk kahvesi (şekersiz)", portion: "1 fincan", kcal: 5),
        Food(name: "Çay (şekersiz)", portion: "1 ince belli bardak", kcal: 2),
        Food(name: "Çay (1 küp şeker)", portion: "1 ince belli bardak", kcal: 20),
        Food(name: "Bal", portion: "1 tatlı kaşığı", kcal: 30),
        Food(name: "Kaşar peyniri", portion: "1 dilim (25 g)", kcal: 95),
        Food(name: "Sucuklu yumurta", portion: "2 yumurta, 4 dilim sucuk", kcal: 330),
        Food(name: "Poğaça", portion: "1 adet", kcal: 280),
        Food(name: "Peynirli börek", portion: "1 dilim (~100 g)", kcal: 300),
        Food(name: "Kaşarlı tost", portion: "1 adet", kcal: 350),
        Food(name: "Ezogelin çorbası", portion: "1 kase (~250 ml)", kcal: 170),
        Food(name: "Tavuk döner dürüm", portion: "1 adet", kcal: 550),
        Food(name: "Lahmacun", portion: "1 adet", kcal: 300),
        Food(name: "Mantı", portion: "1 porsiyon, yoğurtlu", kcal: 450),
        Food(name: "Karnıyarık", portion: "1 porsiyon", kcal: 320),
        Food(name: "Fırın balık", portion: "150 g", kcal: 230),
        Food(name: "Sütlaç", portion: "1 kase", kcal: 260),
        Food(name: "Kuru kayısı", portion: "4 adet", kcal: 70),
        Food(name: "Leblebi", portion: "1 avuç (~30 g)", kcal: 110),
        Food(name: "Mandalina", portion: "2 adet", kcal: 70),
    ]

    /// Every food, with the ones people usually have at this meal first.
    static func foods(for kind: MealKind) -> [Food] {
        let usual: Set<String> = switch kind {
        case .kahvalti:
            ["Menemen", "Haşlanmış yumurta", "Tam buğday ekmeği", "Simit", "Beyaz peynir", "Zeytin", "Yulaf",
             "Çay (şekersiz)", "Çay (1 küp şeker)", "Bal", "Kaşar peyniri", "Sucuklu yumurta", "Poğaça",
             "Peynirli börek", "Kaşarlı tost"]
        case .ogle, .aksam:
            ["Mercimek çorbası", "Izgara tavuk", "Izgara köfte", "Pilav", "Bulgur pilavı", "Tam buğday makarna",
             "Zeytinyağlı fasulye", "Kuru fasulye", "Nohut yemeği", "Mevsim salata", "Domates salatalık", "Cacık",
             "Ayran", "Ezogelin çorbası", "Tavuk döner dürüm", "Lahmacun", "Mantı", "Karnıyarık", "Fırın balık"]
        case .ara:
            ["Yoğurt", "Elma", "Muz", "Ceviz", "Türk kahvesi (şekersiz)", "Ayran", "Çay (şekersiz)",
             "Kuru kayısı", "Leblebi", "Mandalina", "Sütlaç"]
        }
        return foods.filter { usual.contains($0.name) } + foods.filter { !usual.contains($0.name) }
    }

    static let sessions = [
        // A longer out-breath calms without holding the breath, which is safer for beginners.
        GuidedSession(
            id: "nefes", title: "3 dakika nefes", subtitle: "Zihin · uzun nefes ver",
            steps: [
                SessionStep(text: "Burnundan yavaşça nefes al", seconds: 4, phase: .inhale),
                SessionStep(text: "Yavaşça ver, acele etme", seconds: 6, phase: .exhale),
            ],
            totalSeconds: 180, habitID: "nefes"
        ),
        GuidedSession(
            id: "sabah", title: "Sabah açılışı", subtitle: "Hareket · 4 dakika",
            steps: [
                SessionStep(text: "Ayakta dur, ayakların kalça genişliğinde", seconds: 20,
                            detail: "Dizlerin hafif yumuşak, omuzların rahat."),
            ] + Array(repeating: [
                SessionStep(text: "Nefes alırken kollarını yukarı kaldır", seconds: 4, phase: .inhale),
                SessionStep(text: "Nefes verirken indir", seconds: 6, phase: .exhale),
            ], count: 4).flatMap { $0 } + [
                SessionStep(text: "Sağa uzan, sol kolun yukarıda", seconds: 25, detail: "Belini sıkıştırmadan, yana doğru uza."),
                SessionStep(text: "Şimdi sola uzan", seconds: 25, detail: "Sağ kolun yukarıda."),
                SessionStep(text: "Ellerini dizlerine koy, sırtını yuvarla ve aç", seconds: 40,
                            detail: "Nefes verirken yuvarla, alırken göğsünü aç."),
                SessionStep(text: "Kalçanı iki yöne çevir", seconds: 30, detail: "Yavaş ve küçük daireler."),
                SessionStep(text: "Bileklerini ve ayak bileklerini çevir", seconds: 30),
                SessionStep(text: "Dik dur, üç derin nefes al", seconds: 30),
            ]
        ),
        GuidedSession(
            id: "esneme", title: "Akşam esnemesi", subtitle: "Hareket · 5 dakika",
            steps: [
                SessionStep(text: "Dik otur, omuzlarını bırak", seconds: 30, detail: "Birkaç sakin nefes al."),
                SessionStep(text: "Sağ kulağını sağ omzuna yaklaştır", seconds: 30, detail: "Omzunu kaldırma, zorlama."),
                SessionStep(text: "Şimdi sol tarafa", seconds: 30, detail: "Başını geriye atma."),
                SessionStep(text: "Omuzlarını geriye doğru çevir", seconds: 30, detail: "Yavaş ve geniş daireler."),
                SessionStep(text: "Ayakta, dizlerini bükerek öne sark", seconds: 40,
                            detail: "Başın ve kolların serbest. Belin ağrırsa dizlerini daha çok bük."),
                SessionStep(text: "Omur omur yavaşça doğrul", seconds: 20, detail: "Başını en son kaldır."),
                SessionStep(text: "Sırtüstü uzan, dizlerini göğsüne çek", seconds: 40, detail: "Belin yere yaslı, nefesin rahat."),
                SessionStep(text: "Dizler bir yana, bakışın öbür yana", seconds: 25, detail: "Omuzların yerde kalsın."),
                SessionStep(text: "Şimdi öbür taraf", seconds: 25, detail: "Zorlamadan."),
                SessionStep(text: "Kollarını yana aç, sadece nefes al", seconds: 30),
            ],
            habitID: "esne",
            note: "Hamileysen, yakın zamanda ameliyat olduysan ya da belin veya boynun ağrıyorsa önce doktoruna danış. Hamilelikte sırtüstü adımları yan yatarak yap."
        ),
        GuidedSession(
            id: "uyku", title: "Uyku öncesi nefes", subtitle: "Zihin · 4 dakika",
            intro: [SessionStep(text: "Uzan ya da rahat otur", seconds: 20, detail: "Gözlerini kapatabilirsin.")],
            steps: [
                SessionStep(text: "Burnundan nefes al", seconds: 4, phase: .inhale),
                SessionStep(text: "Çok yavaş ver", seconds: 8, phase: .exhale),
            ],
            totalSeconds: 260, habitID: "nefes"
        ),
    ]
}

nonisolated extension DayKey {
    /// Whole days from one key to another; 0 for the same day, nil for a malformed key.
    static func days(from start: String, to end: String) -> Int? {
        func date(_ key: String) -> Date? {
            let numbers = key.split(separator: "-").compactMap { Int($0) }
            guard numbers.count == 3 else { return nil }
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .autoupdatingCurrent
            return calendar.date(from: DateComponents(year: numbers[0], month: numbers[1], day: numbers[2]))
        }
        guard let first = date(start), let second = date(end) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar.dateComponents([.day], from: first, to: second).day
    }
}

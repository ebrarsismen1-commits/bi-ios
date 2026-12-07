import SwiftUI

/// Welcome, six setup steps, then the bi'+ offer. Nothing is saved until the last step.
struct OnboardingFlow: View {
    @Environment(AppModel.self) private var model

    @State private var step = 0
    /// Set on the consent screen after the welcome; saved with everything else at the end.
    @State private var consentDate: Date?
    @State private var goals: Set<String> = []
    @State private var areas: Set<Area> = []
    @State private var habitIDs: Set<String> = []
    @State private var pace: Pace = .dengeli
    @State private var calorieTracking = false
    @State private var weightGoal: WeightGoal = .koru
    @State private var activity: ActivityLevel = .orta
    /// Pregnancy, breastfeeding, an eating disorder history or a condition such as diabetes:
    /// no target is worked out. Only used here, never stored.
    @State private var needsExpert = false
    @State private var ageText = ""
    @State private var heightText = ""
    @State private var weightText = ""
    @State private var nickname = ""
    @State private var avatar = 0
    @State private var reminderHour: Int? = 9

    @State private var showsConsent = false

    private let total = 6

    var body: some View {
        Group {
            switch step {
            case 0 where showsConsent:
                HealthConsentView(onBack: { showsConsent = false }) {
                    consentDate = .now
                    showsConsent = false
                    step = 1
                }
            case 0: WelcomeView { if consentDate == nil { showsConsent = true } else { step = 1 } }
            case 7: PaywallView(onClose: finish, onUnlocked: finish)
            default: setupStep
            }
        }
        .animation(.default, value: step)
        // The welcome and bi'+ steps are teal from edge to edge: a light status bar reads there.
        // Every color on them is fixed, so the scheme changes nothing else.
        .preferredColorScheme((step == 0 && !showsConsent) || step == 7 ? .dark : .light)
    }

    private var setupStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 8) {
                Button { step -= 1 } label: {
                    Image(systemName: "chevron.left")
                        .font(Theme.text(.headline, .semibold))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Geri")
                ProgressSegments(step: step, total: total)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(heading).font(Theme.display(32))
                Text(explanation).font(Theme.text(.body)).foregroundStyle(Theme.muted)
            }
            // The inset keeps selection rings and strokes from being cut at the scroll edges.
            ScrollView {
                stepContent.padding(4).padding(.bottom, 8)
            }
            .padding(.horizontal, -4)
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            VStack(spacing: 10) {
                PrimaryButton(title: step == total ? "Başlayalım" : "Devam", isEnabled: canContinue) { step += 1 }
                Text(footnote).font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 12)
        .padding(.bottom, 16)
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
        .keyboardDoneButton()
    }

    private var heading: String {
        switch step {
        case 1: "Seni buraya ne getirdi?"
        case 2: "Sana ne iyi gelir?"
        case 3: "İlk alışkanlıklarını seç"
        case 4: "Hangi tempoda gidelim?"
        case 5: "Sana ne diyelim?"
        default: "Planın hazır, \(nickname)"
        }
    }

    private var explanation: String {
        switch step {
        case 1: "Birden fazla seçebilirsin."
        case 2: "Alışkanlıklarını buna göre kuruyoruz. Sonra değiştirebilirsin."
        case 3: "Azla başla. İstediğin zaman ekleyip çıkarabilirsin."
        case 4: "Tempo, günde kaç bi' şey hedeflediğini belirler."
        case 5: "Gerçek adın ya da fotoğrafın gerekmiyor."
        default: "İlk bi' şeyini bugün yap; gerisi kendiliğinden gelir."
        }
    }

    private var footnote: String {
        switch step {
        case 1: "Yaklaşık 2 dakika sürer."
        case 2: "Birden fazla seçebilirsin."
        case 3: "\(habitIDs.count) tane seçtin."
        case 4: "Emin değilsen Dengeli ile başla."
        case 5: "Takma adını sonra değiştirebilirsin."
        default: "Alışkanlık takibi ücretsiz. Adan bi'+ ile açılır."
        }
    }

    private var canContinue: Bool {
        switch step {
        case 1: !goals.isEmpty
        case 2: !areas.isEmpty
        case 3: !habitIDs.isEmpty
        case 5: !nickname.trimmingCharacters(in: .whitespaces).isEmpty
        default: true
        }
    }

    /// Habits of the chosen areas first; all of them when no area matches.
    private var suggestedHabits: [Habit] {
        let matching = Catalog.habits.filter { areas.contains($0.area) }
        return matching.isEmpty ? Catalog.habits : matching
    }

    @ViewBuilder private var stepContent: some View {
        switch step {
        case 1:
            VStack(spacing: 10) {
                ForEach(Catalog.goals, id: \.self) { goal in
                    OptionRow(title: goal, isSelected: goals.contains(goal)) { toggle(goal, in: &goals) }
                }
            }
        case 2:
            VStack(spacing: 10) {
                ForEach(Area.allCases) { area in
                    OptionRow(title: area.title, subtitle: area.subtitle, isSelected: areas.contains(area)) {
                        toggle(area, in: &areas)
                    }
                }
            }
        case 3:
            VStack(spacing: 8) {
                ForEach(suggestedHabits) { habit in
                    OptionRow(title: habit.title, subtitle: habit.area.title, isSelected: habitIDs.contains(habit.id)) {
                        toggle(habit.id, in: &habitIDs)
                    }
                }
            }
        case 4:
            VStack(spacing: 10) {
                ForEach(Pace.allCases) { option in
                    OptionRow(title: option.title, subtitle: option.subtitle, isSelected: pace == option) { pace = option }
                }
                Toggle(isOn: $calorieTracking) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Kalori takibi de olsun mu?").font(Theme.text(.body, .semibold))
                        Text("İsteğe bağlı. Kapalıyken hiçbir yerde kalori görmezsin.")
                            .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    }
                }
                .tint(Theme.teal)
                .card(padding: 14, radius: 18)
                if calorieTracking { calorieSetup }
            }
        case 5:
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Takma ad").font(Theme.text(.body, .semibold))
                    TextField("örn. papatya", text: $nickname)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 16)
                        .frame(height: 54)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1.5))
                        .onChange(of: nickname) { _, value in nickname = String(value.prefix(24)) }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Avatar rengin").font(Theme.text(.body, .semibold))
                    HStack(spacing: 10) {
                        ForEach(Theme.avatars.indices, id: \.self) { index in
                            Button { avatar = index } label: {
                                Circle().fill(Theme.avatars[index]).frame(width: 52, height: 52)
                                    .overlay(Circle().stroke(avatar == index ? Theme.ink : Color.white, lineWidth: 3))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Avatar rengi \(index + 1)")
                            .accessibilityAddTraits(avatar == index ? .isSelected : [])
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Günde bi' kez hatırlatalım mı?").font(Theme.text(.body, .semibold))
                    HStack(spacing: 8) {
                        Pill(title: "09.00", isSelected: reminderHour == 9) { reminderHour = 9 }
                        Pill(title: "13.00", isSelected: reminderHour == 13) { reminderHour = 13 }
                        Pill(title: "Gerek yok", isSelected: reminderHour == nil) { reminderHour = nil }
                    }
                }
            }
        default:
            VStack(spacing: 14) {
                IslandView(items: 2, height: 150)
                VStack(spacing: 0) {
                    summaryLine("Alanların", areas.map(\.title).sorted().joined(separator: ", "))
                    Divider()
                    summaryLine("İlk alışkanlıkların", "\(habitIDs.count) tane")
                    Divider()
                    summaryLine("Tempon", "\(pace.title) · günde \(pace.dailyTarget)")
                    Divider()
                    summaryLine("Hatırlatma", reminderHour.map { String(format: "Her gün %02d.00", $0) } ?? "Yok")
                    if calorieTracking, let result = calorieResult {
                        Divider()
                        summaryLine("Kalori hedefi", "\(result.kcal) kcal")
                    }
                }
                .card(padding: 4)
            }
        }
    }

    /// The estimate from the three numbers, or nil until they are all filled in and in range.
    private var calorieResult: CalorieEstimate.Result? {
        guard !needsExpert, let age = Int(ageText), let height = Int(heightText), let weight = Int(weightText) else { return nil }
        return CalorieEstimate.target(age: age, heightCm: height, weightKg: weight, activity: activity, goal: weightGoal)
    }

    private var calorieSetup: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Hamileysen, emziriyorsan, yeme bozukluğu geçmişin ya da diyabet gibi bir sağlık durumun varsa bu hesap sana uygun olmayabilir. Hedefini bir diyetisyen ya da hekimle belirlemeni öneririz.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Pill(title: "Bunlardan biri bana uyuyor", isSelected: needsExpert) { needsExpert.toggle() }
            }
            .card(padding: 14, radius: 18)
            if !needsExpert {
                Text("Şu an neye odaklanmak istersin?").font(Theme.text(.body, .semibold))
                HStack(spacing: 8) {
                    ForEach(WeightGoal.allCases) { option in
                        Pill(title: option.title, isSelected: weightGoal == option) { weightGoal = option }
                    }
                }
                HStack(spacing: 8) {
                    numberField("Yaş", text: $ageText)
                    numberField("Boy (cm)", text: $heightText)
                    numberField("Kilo (kg)", text: $weightText)
                }
                Text("Günlük hareketin").font(Theme.text(.body, .semibold))
                HStack(spacing: 8) {
                    ForEach(ActivityLevel.allCases) { option in
                        Pill(title: option.title, isSelected: activity == option) { activity = option }
                    }
                }
                Text(activity.detail).font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
            }
            VStack(alignment: .leading, spacing: 4) {
                if needsExpert {
                    Text("Hedef koymadan da öğünlerini ve kalorini takip edebilirsin.")
                        .font(Theme.text(.footnote)).foregroundStyle(Theme.ink)
                } else if let age = Int(ageText), age < CalorieEstimate.minimumAge {
                    Text("18 yaşından küçükler için kalori hedefi hesaplamıyoruz. Büyüme döneminde ihtiyaçlar farklıdır; bir uzmana danışabilirsin.")
                        .font(Theme.text(.footnote)).foregroundStyle(Theme.ink)
                } else if let result = calorieResult {
                    Text("Önerilen hedef: \(result.kcal) kcal").font(Theme.text(.body, .semibold))
                    if let note = result.note {
                        Text(note).font(Theme.text(.footnote)).foregroundStyle(Theme.ink)
                    }
                } else {
                    Text("Üç alanı da doldurursan hedefini hesaplarız. Boş bırakıp sonra da belirleyebilirsin.")
                        .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                }
                Text("Tahmini bir değerdir, tıbbi tavsiye değildir. Yaş, boy ve kilon kaydedilmez.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
            }
            .card(padding: 14, radius: 18)
        }
    }

    private func numberField(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(Theme.text(.footnote, .medium)).foregroundStyle(Theme.muted)
            TextField("", text: text)
                .keyboardType(.numberPad)
                .padding(.horizontal, 12)
                .frame(height: 50)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1.5))
                .accessibilityLabel(label)
        }
    }

    private func summaryLine(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(Theme.text(.label)).foregroundStyle(Theme.muted)
            Spacer()
            Text(value).font(Theme.text(.body, .semibold)).multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 48)
    }

    private func toggle<Value: Hashable>(_ value: Value, in set: inout Set<Value>) {
        if set.contains(value) { set.remove(value) } else { set.insert(value) }
    }

    private func finish() {
        model.state.nickname = nickname.trimmingCharacters(in: .whitespaces)
        model.state.avatar = avatar
        model.state.goals = Catalog.goals.filter { goals.contains($0) }
        model.state.areas = Area.allCases.filter { areas.contains($0) }
        model.state.habits = Catalog.habits.filter { habitIDs.contains($0.id) }
        model.state.pace = pace
        model.state.calorieTracking = calorieTracking
        if calorieTracking, let result = calorieResult {
            model.state.calorieTarget = result.kcal
            // Saved as the aim the number was worked out for, e.g. keeping weight when underweight.
            model.state.weightGoal = result.goal
        }
        model.setReminder(hour: reminderHour)
        model.state.healthConsent = consentDate
        model.state.onboarded = true
        model.commit()
    }
}

/// The first screen: the promise and one button.
struct WelcomeView: View {
    let onStart: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("bi'").font(Theme.display(96)).foregroundStyle(Theme.pink)
            IslandView(items: 3, height: 150, showsSky: false)
            Text("Kendi adanı büyüt.\nHep bi' arada.").font(Theme.display(34))
            VStack(alignment: .leading, spacing: 14) {
                bullet("leaf.fill", "bi'+ ile yaptığın her şey adana yeni bir köşe ekler.")
                bullet("face.smiling", "Ruh halin, alışkanlıkların ve nefes seansların tek yerde.")
                bullet("person.3.fill", "Arkadaşlarının adalarını gez, ortak takımadanı kur.")
            }
            Spacer(minLength: 0)
            VStack(spacing: 8) {
                PrimaryButton(title: "Başla", kind: .pink, action: onStart)
                Text("Takma adla katıl. Yüzünü göstermek zorunda değilsin.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.onTeal)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 32)
        .padding(.bottom, 20)
        .foregroundStyle(Color.white)
        .background(Theme.teal.ignoresSafeArea())
    }

    private func bullet(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol).font(Theme.text(.title)).foregroundStyle(Theme.pink).frame(width: 28)
            Text(text).font(Theme.text(.body))
        }
    }
}

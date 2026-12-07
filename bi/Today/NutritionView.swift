import PhotosUI
import SwiftUI

/// Meals, water and, when the person turned it on, calories for today.
struct NutritionView: View {
    @Environment(AppModel.self) private var model
    /// The meal sheet; a nil kind lets it pick one by the time of day.
    @State private var adding: AddingMeal?
    @State private var showsTarget = false
    @State private var targetText = ""
    @State private var targetRefused = false

    private var tracksCalories: Bool { model.state.calorieTracking }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if tracksCalories { summary }
                meals
                plateTip
                water
                Text("1 bardak ≈ 200 ml. Sıcakta, hareketli günlerde ya da emzirirken daha fazlası gerekebilir. Kalp ya da böbrek rahatsızlığın varsa hekiminin önerisine uy.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                PrimaryButton(title: "Öğün ekle", kind: .fuchsia) { adding = AddingMeal(kind: nil) }
                if tracksCalories {
                    Text("Kalori değerleri yaklaşık tahminlerdir. Her gün aynı olmak zorunda değil; haftanın geneline bak.")
                        .multilineTextAlignment(.center)
                        .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
        .foregroundStyle(Theme.ink)
        .background(Theme.ground.ignoresSafeArea())
        .navigationTitle("Beslenme")
        .sheet(item: $adding) { AddMealView(kind: $0.kind) }
        .alert("Günlük kalori hedefi", isPresented: $showsTarget) {
            TextField("örn. 1900", text: $targetText).keyboardType(.numberPad)
            // Text that is not a number is refused, never read as "no goal".
            Button("Kaydet") { targetRefused = Int(targetText).map { !model.setCalorieTarget($0) } ?? true }
            Button("Hedefi kaldır") { model.setCalorieTarget(nil) }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("İstersen 1200 ile 5000 kcal arasında bir hedef yaz. Hedefsiz takip etmek de olur.")
        }
        .alert("Bu hedef kaydedilmedi", isPresented: $targetRefused) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text("Hedef 1200 ile 5000 kcal arasında olmalı.")
        }
    }

    private var summary: some View {
        let eaten = model.today.kcalEaten
        let target = model.state.calorieTarget
        let fraction = target.map { min(Double(eaten) / Double($0), 1) } ?? 0
        return HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Theme.pinkSoft, lineWidth: 12)
                Circle().trim(from: 0, to: fraction)
                    .stroke(Theme.fuchsia, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Text("\(eaten)").font(Theme.display(22))
                    Text(target.map { "/ \($0) kcal" } ?? "kcal").font(Theme.text(.caption)).foregroundStyle(Theme.muted)
                }
            }
            .frame(width: 104, height: 104)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(target.map { "\(eaten) / \($0) kilokalori" } ?? "\(eaten) kilokalori")
            VStack(alignment: .leading, spacing: 8) {
                // Shown apart from what was eaten and never subtracted from it.
                Text("Hareketle yaklaşık \(model.today.kcalBurned) kcal")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                Button(target == nil ? "Hedef belirle" : "Hedefi değiştir") {
                    targetText = target.map { "\($0)" } ?? ""
                    showsTarget = true
                }
                .font(Theme.text(.label, .semibold))
                .foregroundStyle(Theme.teal)
                .frame(minHeight: 44)
            }
        }
        .card(padding: 18)
    }

    private var meals: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(MealKind.allCases) { kind in
                let items = model.today.meals.filter { $0.kind == kind }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(kind.title).font(Theme.text(.body, .semibold))
                        Spacer()
                        if tracksCalories, !items.isEmpty {
                            Text("\(items.reduce(0) { $0 + ($1.kcal ?? 0) }) kcal")
                                .font(Theme.text(.body, .semibold))
                        }
                        Button { adding = AddingMeal(kind: kind) } label: {
                            Image(systemName: "plus.circle.fill").font(Theme.text(.title))
                                .foregroundStyle(Theme.fuchsia).frame(width: 44, height: 44)
                        }
                        // A full-size tap target that does not make the row taller.
                        .padding(.vertical, -10)
                        .accessibilityLabel("\(kind.title) ekle")
                    }
                    if items.isEmpty {
                        Text("Henüz eklenmedi").font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                    }
                    ForEach(items) { meal in
                        HStack {
                            Text(meal.title).font(Theme.text(.label))
                            Spacer()
                            Button { model.removeMeal(meal) } label: {
                                Image(systemName: "xmark.circle.fill").font(Theme.text(.title))
                                    .foregroundStyle(Theme.muted).frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("\(meal.title) sil")
                        }
                    }
                }
                .padding(.vertical, 12)
                if kind != MealKind.allCases.last { Divider() }
            }
        }
        .padding(.horizontal, 12)
        .card(padding: 4)
    }

    private var plateTip: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Tabağını dengele").font(Theme.text(.body, .semibold))
            Text("Yarısı sebze ya da salata, çeyreği protein (yumurta, tavuk, balık, baklagil), çeyreği tam tahıl. Yanına yoğurt ya da ayran.")
                .font(Theme.text(.footnote)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14, radius: 18)
    }

    private var water: some View {
        HStack {
            Text("Su").font(Theme.text(.body, .semibold))
            Spacer()
            Button { model.setWater(model.today.water - 1) } label: {
                Image(systemName: "minus.circle.fill").font(Theme.text(.symbolXL)).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Bir bardak azalt")
            Text("\(model.today.water) / 8 bardak").font(Theme.text(.label)).frame(minWidth: 96)
            Button { model.setWater(model.today.water + 1) } label: {
                Image(systemName: "plus.circle.fill").font(Theme.text(.symbolXL)).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Bir bardak ekle")
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .frame(minHeight: 56)
        .background(Theme.tealSoft, in: RoundedRectangle(cornerRadius: 18))
    }
}

/// Which meal the add sheet opens on.
private struct AddingMeal: Identifiable {
    let id = UUID()
    let kind: MealKind?
}

/// The sheet for logging a meal: pick from common foods or type one in.
struct AddMealView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var kind: MealKind
    @State private var query = ""
    @State private var selected: Set<Food> = []
    @State private var customName = ""
    @State private var customKcal = ""
    // A photo or a description, estimated by the assistant.
    @State private var describe = ""
    @State private var photo: UIImage?
    @State private var photoItem: PhotosPickerItem?
    @State private var showsCamera = false
    @State private var showsConsent = false
    @State private var isEstimating = false
    @State private var estimate: MealEstimate?
    @State private var picked: Set<Int> = []
    @State private var estimateError: AssistantError?

    private var tracksCalories: Bool { model.state.calorieTracking }

    /// Opens on the given meal, or on the one that fits the time of day.
    init(kind: MealKind? = nil) {
        _kind = State(initialValue: kind ?? MealKind.likely(at: .now))
    }

    private var foods: [Food] {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return Catalog.foods(for: kind) }
        return Catalog.foods.filter { $0.name.localizedCaseInsensitiveContains(text) }
    }

    private var canSave: Bool {
        !selected.isEmpty || !picked.isEmpty || !customName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        ForEach(MealKind.allCases) { option in
                            Pill(title: option == .ara ? "Ara" : option.title, isSelected: kind == option) { kind = option }
                        }
                    }
                    if model.assistant != nil { guess }
                    field("Yemek ara, örn. mercimek çorbası", text: $query)
                    VStack(spacing: 0) {
                        ForEach(foods) { food in
                            Button { toggle(food) } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(food.name).font(Theme.text(.body, .semibold))
                                        Text(tracksCalories ? "\(food.portion) · \(food.kcal) kcal" : food.portion)
                                            .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Image(systemName: selected.contains(food) ? "checkmark.circle.fill" : "plus.circle")
                                        .font(Theme.text(.symbolLarge)).foregroundStyle(Theme.teal)
                                }
                                .frame(minHeight: 56)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected.contains(food) ? .isSelected : [])
                            if food != foods.last { Divider() }
                        }
                        if foods.isEmpty {
                            Text("Sonuç yok. Aşağıdan kendin yazabilirsin.")
                                .font(Theme.text(.footnote)).foregroundStyle(Theme.muted).frame(minHeight: 56)
                        }
                    }
                    .padding(.horizontal, 12)
                    .card(padding: 4)
                    Text("Listede yoksa").font(Theme.text(.body, .semibold))
                    field("Ne yedin?", text: $customName)
                    if tracksCalories {
                        field("Kalori (isteğe bağlı)", text: $customKcal).keyboardType(.numberPad)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            // Pinned, so a pick near the top of the long list can be saved without scrolling.
            .safeAreaInset(edge: .bottom) {
                PrimaryButton(title: "\(kind.title) olarak ekle", isEnabled: canSave, action: save)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    .padding(.bottom, 8)
                    .background(Theme.ground)
            }
            .keyboardDoneButton()
            .foregroundStyle(Theme.ink)
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle("Öğün ekle")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showsConsent) { AssistantConsentView(onAllow: runEstimate) }
            .fullScreenCover(isPresented: $showsCamera) {
                CameraPicker { image in usePhoto(image) }.ignoresSafeArea()
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        usePhoto(image)
                    }
                    photoItem = nil
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Kapat") { dismiss() } }
            }
        }
    }

    /// "Fotoğrafla ya da anlatarak": the assistant lists the foods, the person picks what to add.
    private var guess: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Fotoğrafla ya da anlatarak").font(Theme.text(.body, .semibold))
            HStack(spacing: 8) {
                if CameraPicker.isAvailable {
                    Button { showsCamera = true } label: { Label("Fotoğraf çek", systemImage: "camera.fill") }
                        .buttonStyle(SoftButtonStyle())
                }
                PhotosPicker(selection: $photoItem, matching: .images) { Label("Galeriden seç", systemImage: "photo.fill") }
                    .buttonStyle(SoftButtonStyle())
            }
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
                    .frame(height: 140).frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .accessibilityLabel("Seçtiğin öğün fotoğrafı")
            }
            HStack(spacing: 8) {
                field("Ya da anlat: 1 kase mercimek, yarım ekmek", text: $describe)
                    .submitLabel(.go)
                    .onSubmit(estimateTapped)
                Button(action: estimateTapped) {
                    Image(systemName: "sparkles").font(Theme.text(.title))
                        .foregroundStyle(Color.white)
                        .frame(width: 54, height: 54)
                        .background(Theme.fuchsia.opacity(canEstimate ? 1 : 0.4), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .disabled(!canEstimate)
                .accessibilityLabel("Tahmin et")
            }
            if isEstimating {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Tabağa bakıyorum…").font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                }
            }
            if let estimateError {
                Text(estimateError.message).font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
            }
            if let estimate { estimated(estimate) }
        }
    }

    private func estimated(_ estimate: MealEstimate) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if !estimate.isFood {
                Text("Burada bi' yiyecek göremedim. Başka bir fotoğraf dene ya da yazarak anlat.")
                    .font(Theme.text(.footnote)).foregroundStyle(Theme.muted).padding(.vertical, 12)
            }
            ForEach(Array(estimate.items.enumerated()), id: \.offset) { index, item in
                Button {
                    if picked.contains(index) { picked.remove(index) } else { picked.insert(index) }
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).font(Theme.text(.body, .semibold))
                            Text(tracksCalories ? "\(item.portion) · yaklaşık \(item.kcal) kcal" : item.portion)
                                .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Image(systemName: picked.contains(index) ? "checkmark.circle.fill" : "plus.circle")
                            .font(Theme.text(.symbolLarge)).foregroundStyle(Theme.teal)
                    }
                    .frame(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(picked.contains(index) ? .isSelected : [])
                if index < estimate.items.count - 1 { Divider() }
            }
            if !estimate.note.isEmpty {
                Text(estimate.note).font(Theme.text(.footnote)).foregroundStyle(Theme.muted).padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 12)
        .card(padding: 4)
    }

    private var canEstimate: Bool {
        !isEstimating && (photo != nil || !describe.trimmingCharacters(in: .whitespaces).isEmpty)
    }

    private func usePhoto(_ image: UIImage) {
        photo = image
        estimateTapped()
    }

    private func estimateTapped() {
        guard canEstimate else { return }
        if model.assistantAllowed { runEstimate() } else { showsConsent = true }
    }

    private func runEstimate() {
        guard let assistant = model.assistant, canEstimate else { return }
        let text = describe.trimmingCharacters(in: .whitespaces)
        let jpeg = photo.flatMap { MealPhoto.jpeg($0) }
        isEstimating = true
        estimateError = nil
        Task {
            do {
                let result = try await assistant.estimateMeal(text: text.isEmpty ? nil : String(text.prefix(300)), jpeg: jpeg)
                estimate = result
                picked = Set(result.items.indices)
            } catch {
                estimateError = error as? AssistantError ?? .offline
            }
            isEstimating = false
        }
    }

    private func field(_ prompt: String, text: Binding<String>) -> some View {
        TextField(prompt, text: text)
            .padding(.horizontal, 16)
            .frame(height: 54)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1.5))
    }

    private func toggle(_ food: Food) {
        if selected.contains(food) { selected.remove(food) } else { selected.insert(food) }
    }

    private func save() {
        var meals = Catalog.foods.filter { selected.contains($0) }.map {
            Meal(kind: kind, title: $0.name, kcal: tracksCalories ? $0.kcal : nil)
        }
        if let estimate { meals += estimate.meals(picked, kind: kind, tracksCalories: tracksCalories) }
        let name = customName.trimmingCharacters(in: .whitespaces)
        if !name.isEmpty {
            let kcal = tracksCalories ? Int(customKcal).flatMap { (0...5000).contains($0) ? $0 : nil } : nil
            meals.append(Meal(kind: kind, title: String(name.prefix(60)), kcal: kcal))
        }
        model.addMeals(meals)
        dismiss()
    }
}

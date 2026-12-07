import MapKit
import SwiftUI

/// Records an outdoor workout with GPS: pick what you are doing, start, pause, finish, save.
/// Opened from "Hareket".
struct RouteWorkoutView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var tracker = RouteTracker()
    @State private var kind: WorkoutKind = .kosu
    @State private var camera: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var confirmsDiscard = false

    var body: some View {
        ZStack(alignment: .top) {
            map.ignoresSafeArea()
            HStack {
                if tracker.phase == .idle || tracker.phase == .denied {
                    roundButton("xmark", label: "Kapat") { dismiss() }
                }
                Spacer()
                if tracker.phase == .running, !tracker.hasFix {
                    Text("GPS aranıyor…")
                        .font(Theme.text(.label, .semibold))
                        .padding(.horizontal, 14).frame(height: 36)
                        .background(Color.white, in: Capsule())
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .safeAreaInset(edge: .bottom) { panel }
        .foregroundStyle(Theme.ink)
        .confirmationDialog("Bu antrenman kaydedilmesin mi?", isPresented: $confirmsDiscard, titleVisibility: .visible) {
            Button("Kaydetmeden çık", role: .destructive) {
                tracker.reset()
                dismiss()
            }
            Button("Vazgeç", role: .cancel) {}
        }
        .onDisappear { tracker.reset() }
    }

    private var map: some View {
        Map(position: $camera) {
            ForEach(Array((tracker.log?.segments ?? []).enumerated()), id: \.offset) { _, segment in
                if segment.count > 1 {
                    MapPolyline(coordinates: segment.map(\.coordinate))
                        .stroke(Theme.fuchsia, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                }
            }
            UserAnnotation()
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls { MapUserLocationButton() }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch tracker.phase {
            case .idle: choose
            case .running, .paused: live
            case .finished: summary
            case .denied: denied
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.ground, in: RoundedRectangle(cornerRadius: 28))
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
    }

    // MARK: Phases

    private var choose: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Ne yapıyorsun?").font(Theme.display(24))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(WorkoutKind.outdoor) { option in
                        Button { kind = option } label: {
                            Label(option.title, systemImage: option.symbol)
                                .font(Theme.text(.label, kind == option ? .semibold : .medium))
                                .foregroundStyle(kind == option ? Color.white : Theme.ink)
                                .padding(.horizontal, 16).frame(minHeight: 46)
                                .background(kind == option ? Theme.teal : Color.white, in: Capsule())
                                .overlay(Capsule().stroke(kind == option ? Theme.teal : Theme.line, lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(kind == option ? .isSelected : [])
                    }
                }
            }
            Text(RouteTracker.runsInBackground
                 ? "Rotan yalnız bu telefonda kalır; mesafe ve süre kaydedilir."
                 : "Kayıt sürerken ekran açık kalır. Rotan yalnız bu telefonda kalır; mesafe ve süre kaydedilir.")
                .font(Theme.text(.footnote)).foregroundStyle(Theme.muted)
            PrimaryButton(title: "Başlat", kind: .fuchsia) { tracker.start(kind) }
        }
    }

    private var live: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let log = tracker.log
            let current = log?.kind ?? kind
            let seconds = log?.elapsed(at: context.date) ?? 0
            let meters = log?.meters ?? 0
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Label(current.title, systemImage: current.symbol)
                        .font(Theme.text(.label, .semibold)).foregroundStyle(Theme.teal)
                    Spacer()
                    if tracker.phase == .paused {
                        Text("Duraklatıldı").font(Theme.text(.label, .semibold)).foregroundStyle(Theme.fuchsia)
                    }
                }
                Text(RouteFormat.duration(seconds))
                    .font(Theme.display(56)).monospacedDigit()
                    .accessibilityLabel("Süre \(RouteFormat.duration(seconds))")
                HStack(spacing: 10) {
                    figure("Mesafe", RouteFormat.distance(meters))
                    figure(RouteFormat.paceTitle(current), RouteFormat.pace(current, meters: meters, seconds: seconds))
                }
                HStack(spacing: 12) {
                    if tracker.phase == .paused {
                        PrimaryButton(title: "Devam et") { tracker.resume() }
                    } else {
                        PrimaryButton(title: "Duraklat", kind: .pink) { tracker.pause() }
                    }
                    PrimaryButton(title: "Bitir", kind: .fuchsia) { tracker.finish() }
                }
            }
        }
    }

    @ViewBuilder private var summary: some View {
        if let workout = tracker.workout {
            VStack(alignment: .leading, spacing: 14) {
                Text("Bravo!").font(Theme.display(28))
                HStack(spacing: 10) {
                    figure("Mesafe", RouteFormat.distance(Double(workout.meters ?? 0)))
                    figure("Süre", "\(workout.minutes) dk")
                    figure("Tahmini", "\(workout.kcal) kcal")
                }
                PrimaryButton(title: "Kaydet", kind: .fuchsia) {
                    model.addWorkout(workout)
                    tracker.reset()
                    dismiss()
                }
                Button("Kaydetme") { confirmsDiscard = true }
                    .font(Theme.text(.label, .semibold)).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
    }

    private var denied: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Konum izni gerekli").font(Theme.display(24))
            Text("Rotanı çizmek için bi'nin konumuna ihtiyacı var. Ayarlar'dan \"Uygulamayı Kullanırken\" seçebilirsin.")
                .font(Theme.text(.label)).foregroundStyle(Theme.muted)
            PrimaryButton(title: "Ayarları aç") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
    }

    // MARK: Pieces

    private func figure(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(Theme.text(.caption, .medium)).foregroundStyle(Theme.muted)
            Text(value).font(Theme.display(22)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }
        .card(padding: 12, radius: 18)
    }

    private func roundButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(Theme.text(.headline, .bold))
                .frame(width: 44, height: 44).background(Color.white, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

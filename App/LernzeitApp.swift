import SwiftUI

@main
struct LernzeitApp: App {
    @StateObject private var store = Store.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .onOpenURL { url in
                    // lernzeit://stop  → Beenden-Dialog (aus Widget / Dynamic Island)
                    if url.host == "stop", store.data.active != nil {
                        store.stopRequested = true
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.reload()
                LiveActivityManager.sync(with: store.data)
            }
        }
    }
}

enum AppTab: Hashable { case today, stats, history, settings }

struct ContentView: View {
    @EnvironmentObject var store: Store
    @State private var tab: AppTab = .today

    var body: some View {
        TabView(selection: $tab) {
            TodayView()
                .tabItem { Label("Heute", systemImage: "timer") }
                .tag(AppTab.today)
            StatsView()
                .tabItem { Label("Statistik", systemImage: "chart.bar.xaxis") }
                .tag(AppTab.stats)
            HistoryView()
                .tabItem { Label("Verlauf", systemImage: "list.bullet") }
                .tag(AppTab.history)
            SettingsView()
                .tabItem { Label("Mehr", systemImage: "slider.horizontal.3") }
                .tag(AppTab.settings)
        }
        .tint(Theme.accent)
        .sheet(isPresented: $store.stopRequested, onDismiss: { store.pendingStartKey = nil }) {
            StopSheet()
                .environmentObject(store)
                .presentationDetents([.large])
                .presentationCornerRadius(34)
        }
        .sheet(item: $store.pickerTarget) { target in
            SubjectPickerSheet(target: target)
                .environmentObject(store)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(34)
        }
        .onChange(of: store.stopRequested) { _, requested in
            if requested { tab = .today }
        }
    }
}

/// „Welches Fach?“ – erscheint beim Start eines Lernblocks.
struct SubjectPickerSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let target: PickTarget

    var body: some View {
        let act = store.data.acts[target.key] ?? .unknown
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 4) {
                    Text("\(act.emoji) \(act.name)").font(.title2.weight(.bold))
                    Text("Welches Fach?").foregroundStyle(.secondary)
                }
                .padding(.top, 24)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(store.data.subjects, id: \.self) { s in
                        subjectButton(s, color: Color(hex: store.data.subjectColor(s)))
                    }
                }
                subjectButton(nil, color: .gray)

                Text("Du kannst das Fach während des Blocks jederzeit wechseln – die Zeit wird dann pro Fach aufgeteilt.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(20)
        }
        .background(AppBackground())
    }

    private func subjectButton(_ s: String?, color: Color) -> some View {
        Button {
            store.start(key: target.key, subject: s)
            dismiss()
        } label: {
            Text(s ?? "Ohne Fach")
                .font(.headline)
                .foregroundStyle(s == nil ? Color.secondary : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(color.opacity(0.22)))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(color.opacity(0.6), lineWidth: 1.5))
        }
        .buttonStyle(TilePressStyle())
    }
}

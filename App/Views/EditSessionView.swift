import SwiftUI

/// Session bearbeiten oder nachtragen.
struct EditSessionView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let target: EditTarget

    @State private var key = ""
    @State private var subject = ""
    @State private var start = Date().addingTimeInterval(-3600)
    @State private var end = Date()
    @State private var pause = 0
    @State private var note = ""
    @State private var confirmDelete = false
    @State private var loaded = false

    private var existing: Session? {
        if case .session(let s) = target { return s }
        return nil
    }

    private var options: [Act] {
        var list = store.data.selectableActs
        if let s = existing {
            let a = store.data.act(of: s)
            if !list.contains(where: { $0.key == a.key }) { list.append(a) }
        }
        return list
    }

    private var subjectOptions: [String] {
        var list = store.data.subjects
        if !subject.isEmpty && !list.contains(subject) { list.append(subject) }
        return list
    }

    private var gross: Double { max(0, end.timeIntervalSince(start) / 60) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Aktivität", selection: $key) {
                        ForEach(options) { a in Text("\(a.emoji) \(a.name)").tag(a.key) }
                    }
                    Picker("Fach", selection: $subject) {
                        Text("—").tag("")
                        ForEach(subjectOptions, id: \.self) { Text($0).tag($0) }
                    }
                }
                Section {
                    DatePicker("Beginn", selection: $start)
                    DatePicker("Ende", selection: $end, in: start...)
                    Stepper("Pause: \(pause) min", value: $pause, in: 0...max(0, Int(gross)), step: 5)
                } footer: {
                    Text("Netto: \(Fmt.dur(max(0, gross - Double(pause))))")
                }
                Section {
                    TextField("Notiz", text: $note)
                }
                if existing != nil {
                    Section {
                        Button("Session löschen", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle(existing == nil ? "Nachtragen" : "Bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Sichern") { save() }.disabled(end <= start || key.isEmpty)
                }
            }
            .onAppear(perform: setup)
            .confirmationDialog("Session löschen?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) {
                    if let s = existing { store.deleteSession(id: s.id) }
                    dismiss()
                }
            }
        }
    }

    private func setup() {
        guard !loaded else { return }
        loaded = true
        if let s = existing {
            key = store.data.act(of: s).key
            subject = s.subject ?? ""
            start = s.startDate
            end = s.endDate
            pause = Int(s.pauseMin.rounded())
            note = s.note
        } else {
            key = store.data.selectableActs.first?.key ?? ""
        }
    }

    private func save() {
        let act = store.data.acts[key] ?? store.data.act(of: existing ?? Session(cat: key, sub: nil, subject: nil, start: 0, end: 0, pauseMin: 0))
        let s = Session(id: existing?.id ?? UUID().uuidString,
                        cat: act.cat, sub: act.sub,
                        subject: subject.isEmpty ? nil : subject,
                        start: start.ms, end: end.ms,
                        pauseMin: min(Double(pause), gross),
                        note: note.trimmingCharacters(in: .whitespaces))
        store.upsert(s)
        dismiss()
    }
}

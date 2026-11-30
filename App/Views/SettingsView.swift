import SwiftUI
import UniformTypeIdentifiers

struct ExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var newSubject = ""
    @State private var exportDoc: ExportDocument?
    @State private var exportType: UTType = .json
    @State private var exportName = "lernzeit-backup"
    @State private var showExport = false
    @State private var showImport = false
    @State private var pendingImport: AppData?
    @State private var confirmReset = false
    @State private var info: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Tagesziel Lernzeit") {
                    Stepper(value: Binding(get: { store.data.settings.goalMin }, set: { store.setGoal($0) }),
                            in: 15...960, step: 15) {
                        HStack {
                            Text("Ziel pro Tag")
                            Spacer()
                            Text(Fmt.dur(Double(store.data.settings.goalMin))).foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                }

                Section {
                    ForEach(store.data.categories) { c in
                        NavigationLink {
                            CategoryEditView(category: c).environmentObject(store)
                        } label: {
                            HStack(spacing: 12) {
                                Text(c.emoji)
                                    .frame(width: 34, height: 34)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(hex: c.color).opacity(0.22)))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.name + (c.archived ? " (archiviert)" : ""))
                                    Text((c.subs.isEmpty ? "Keine Unterteilung" : c.subs.map(\.name).joined(separator: ", "))
                                         + (c.study ? " · zählt als Lernzeit" : ""))
                                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            .opacity(c.archived ? 0.5 : 1)
                        }
                    }
                    NavigationLink {
                        CategoryEditView(category: nil).environmentObject(store)
                    } label: {
                        Label("Neue Kategorie", systemImage: "plus")
                    }
                } header: {
                    Text("Kategorien")
                }

                Section {
                    ForEach(store.data.subjects, id: \.self) { Text($0) }
                        .onDelete { store.removeSubjects(at: $0) }
                    HStack {
                        TextField("z. B. Analysis I", text: $newSubject)
                            .onSubmit(addSubject)
                        Button("Hinzufügen", action: addSubject)
                            .disabled(newSubject.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text("Fächer / Module")
                } footer: {
                    Text("Beim Start eines Lernblocks wählst du das Fach. Während des Blocks kannst du jederzeit wechseln – die Statistik zeigt dann, wie viel Zeit in welches Fach fließt. Zum Löschen nach links wischen.")
                }

                Section {
                    Button {
                        exportDoc = ExportDocument(data: store.data.exportJSON())
                        exportType = .json
                        exportName = "lernzeit-backup-\(Fmt.isoDay(Date()))"
                        showExport = true
                    } label: { Label("Backup exportieren (JSON)", systemImage: "square.and.arrow.up") }

                    Button {
                        exportDoc = ExportDocument(data: store.data.exportCSV())
                        exportType = .commaSeparatedText
                        exportName = "lernzeit-\(Fmt.isoDay(Date()))"
                        showExport = true
                    } label: { Label("Als CSV exportieren", systemImage: "tablecells") }

                    Button { showImport = true } label: {
                        Label("Backup importieren", systemImage: "square.and.arrow.down")
                    }

                    Button(role: .destructive) { confirmReset = true } label: {
                        Label("Alle Daten löschen", systemImage: "trash")
                    }
                } header: {
                    Text("Daten")
                } footer: {
                    Text("Backups der Web-App können hier direkt importiert werden.")
                }

                Section("Widget & Info") {
                    LabeledContent("Datenaustausch mit Widget", value: AppGroup.isShared ? "aktiv ✅" : "nicht verfügbar ⚠️")
                    LabeledContent("Gespeicherte Sessions", value: "\(store.data.sessions.count)")
                    if !AppGroup.isShared {
                        Text("Die App Group wurde beim Signieren nicht übernommen. Timer in der Dynamic Island funktioniert trotzdem, das Home-Widget sieht aber keine Daten.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle("Mehr")
            .fileExporter(isPresented: $showExport, document: exportDoc, contentType: exportType,
                          defaultFilename: exportName) { result in
                if case .success = result { info = "Exportiert" }
            }
            .fileImporter(isPresented: $showImport, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                if let d = try? Data(contentsOf: url), let parsed = try? JSONDecoder().decode(AppData.self, from: d) {
                    pendingImport = parsed
                } else {
                    info = "Ungültige Backup-Datei"
                }
            }
            .alert("Backup importieren?",
                   isPresented: Binding(get: { pendingImport != nil }, set: { if !$0 { pendingImport = nil } })) {
                Button("Ersetzen", role: .destructive) {
                    if let p = pendingImport { store.replaceAll(p); info = "Backup importiert" }
                    pendingImport = nil
                }
                Button("Abbrechen", role: .cancel) { pendingImport = nil }
            } message: {
                Text("\(pendingImport?.sessions.count ?? 0) Sessions. Deine aktuellen Daten werden ersetzt.")
            }
            .confirmationDialog("Wirklich ALLE Daten löschen? Das kann nicht rückgängig gemacht werden.",
                                isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Alles löschen", role: .destructive) { store.resetAll() }
            }
            .alert(info ?? "", isPresented: Binding(get: { info != nil }, set: { if !$0 { info = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private func addSubject() {
        store.addSubject(newSubject)
        newSubject = ""
    }
}

struct CategoryEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ActivityCategory
    private let isNew: Bool

    init(category: ActivityCategory?) {
        _draft = State(initialValue: category ?? ActivityCategory(name: "", emoji: "⭐️", color: "#30D158", study: false))
        isNew = category == nil
    }

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $draft.name)
                HStack {
                    Text("Emoji")
                    Spacer()
                    TextField("", text: $draft.emoji).multilineTextAlignment(.trailing).frame(width: 60)
                }
                ColorPicker("Farbe", selection: colorBinding($draft.color), supportsOpacity: false)
                Toggle("Zählt als Lernzeit", isOn: $draft.study)
                Toggle("Läuft automatisch, wenn nichts anderes läuft", isOn: $draft.idle)
            }

            Section {
                ForEach($draft.subs) { $sub in
                    HStack(spacing: 10) {
                        TextField("🙂", text: $sub.emoji).frame(width: 36)
                        TextField("Name", text: $sub.name)
                        ColorPicker("", selection: colorBinding($sub.color), supportsOpacity: false).labelsHidden()
                    }
                }
                .onDelete { draft.subs.remove(atOffsets: $0) }
                Button {
                    draft.subs.append(SubCategory(name: "", emoji: "", color: draft.color))
                } label: {
                    Label("Unterteilung hinzufügen", systemImage: "plus")
                }
            } header: {
                Text("Unterteilungen")
            } footer: {
                Text("Jede Unterteilung bekommt eine eigene Start-Kachel (wie „Serie bearbeiten“ / „Vorlesung schauen“). Sessions gelöschter Unterteilungen zählen zur Hauptkategorie.")
            }

            if !isNew {
                Section {
                    let used = store.isCategoryUsed(draft.id)
                    Button(used ? (draft.archived ? "Wiederherstellen" : "Archivieren") : "Löschen", role: .destructive) {
                        store.archiveOrDeleteCategory(draft.id)
                        dismiss()
                    }
                    .disabled(store.data.active?.cat == draft.id)
                } footer: {
                    Text("Kategorien mit erfassten Sessions werden archiviert, damit die Statistik erhalten bleibt.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .navigationTitle(isNew ? "Neue Kategorie" : "Bearbeiten")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Sichern") {
                    store.upsertCategory(draft)
                    dismiss()
                }
                .disabled(draft.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private func colorBinding(_ hex: Binding<String>) -> Binding<Color> {
        Binding(get: { Color(hex: hex.wrappedValue) }, set: { hex.wrappedValue = $0.hexString })
    }
}

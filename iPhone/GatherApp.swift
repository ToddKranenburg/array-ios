import SwiftUI
import AppIntents

@main
struct GatherApp: App {
    @UIApplicationDelegateAdaptor(PhoneDelegate.self) private var delegate
    var body: some Scene {
        WindowGroup { ListsView().tint(Color(red: 0.16, green: 0.39, blue: 0.34)) }
    }
}

@MainActor
final class ListViewModel: ObservableObject {
    @Published var lists: [GatherList] = []
    @Published var error: String?
    func refresh() {
        do { lists = try GatherStore.shared.snapshot().lists }
        catch { self.error = "Couldn’t read your lists. Your saved file has not been changed. \(error.localizedDescription)" }
    }
    @discardableResult func perform(_ action: () throws -> Void) -> Bool {
        do { try action(); refresh(); return true }
        catch { self.error = error.localizedDescription; return false }
    }
}

struct ListsView: View {
    @StateObject private var model = ListViewModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showCreate = false
    @State private var name = ""
    @State private var pendingDelete: GatherList?
    @State private var showHelp = false
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Make room for a thought.").font(.title2.weight(.semibold))
                        Text("Ideas, possibilities, things to keep.\nNo due dates. No checkboxes.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }.padding(.vertical, 12)
                }.listRowBackground(Color.clear)
                if model.lists.isEmpty {
                    Section {
                        ContentUnavailableView {
                            Label("Your first list starts here", systemImage: "text.badge.plus")
                        } description: {
                            Text("Try Business Ideas, Places to Go, or Books to Read.")
                        } actions: {
                            Button("Create a list") { name = ""; showCreate = true }.buttonStyle(.borderedProminent)
                        }
                    }
                } else {
                    Section("Your lists") {
                        ForEach(model.lists) { list in
                            NavigationLink {
                                ItemsView(model: model, listID: list.id)
                            } label: {
                                HStack(spacing: 14) {
                                    Image(systemName: "text.alignleft").font(.title3).foregroundStyle(.tint)
                                        .frame(width: 40, height: 44).background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(list.name).font(.headline)
                                        Text("\(list.items.count) \(list.items.count == 1 ? "thought" : "thoughts")").font(.caption).foregroundStyle(.secondary)
                                    }.padding(.vertical, 6)
                                }
                            }.swipeActions {
                                Button("Delete", role: .destructive) { pendingDelete = list }
                            }
                        }
                    }
                }
                Section {
                    Button { showHelp = true } label: {
                        Label("Capture a thought with Siri", systemImage: "waveform")
                    }
                }
            }
            .navigationTitle("array")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { name = ""; showCreate = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Create list")
                }
            }
            .alert("New list", isPresented: $showCreate) {
                TextField("List name", text: $name)
                Button("Create") { model.perform { _ = try GatherStore.shared.createList(name) } }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Choose a name you’ll recognize when speaking.") }
            .confirmationDialog("Delete \(pendingDelete?.name ?? "list")?", isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }), titleVisibility: .visible) {
                Button("Delete list and all its items", role: .destructive) {
                    if let list = pendingDelete { model.perform { try GatherStore.shared.deleteList(list.id) } }
                    pendingDelete = nil
                }
            } message: { Text("This cannot be undone.") }
            .sheet(isPresented: $showHelp) { VoiceHelpView() }
            .alert("Couldn’t finish", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
                Button("OK") { model.error = nil }
            } message: { Text(model.error ?? "") }
            .onAppear { model.refresh() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { model.refresh() } }
            .onReceive(NotificationCenter.default.publisher(for: .gatherChanged).receive(on: RunLoop.main)) { _ in model.refresh() }
        }
    }
}

struct ItemDraft: Identifiable {
    let id = UUID()
    var itemID: UUID?
    var text: String
}

struct ItemsView: View {
    @ObservedObject var model: ListViewModel
    let listID: UUID
    @State private var draft: ItemDraft?
    @State private var showRename = false
    @State private var name = ""
    @State private var deletion: GatherItem?
    private var list: GatherList? { model.lists.first { $0.id == listID } }
    var body: some View {
        List {
            if let list {
                if list.items.isEmpty {
                    ContentUnavailableView("A place for your thoughts", systemImage: "text.bubble", description: Text("Add your first thought below, or capture it with Siri."))
                }
                ForEach(list.items) { item in
                    Button { draft = ItemDraft(itemID: item.id, text: item.text) } label: {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(item.text).font(.body).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                            Text(item.createdAt, style: .date).font(.caption2).foregroundStyle(.secondary)
                        }.padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
                    }.accessibilityHint("Edit thought")
                        .swipeActions { Button("Delete", role: .destructive) { deletion = item } }
                }
            } else { Text("This list no longer exists.") }
        }
        .navigationTitle(list?.name ?? "List")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Rename") { name = list?.name ?? ""; showRename = true }.disabled(list == nil)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button { draft = ItemDraft(text: "") } label: {
                Label("Add a thought", systemImage: "plus").font(.headline).frame(maxWidth: .infinity).padding(8)
            }.buttonStyle(.borderedProminent).padding().background(.bar).disabled(list == nil)
        }
        .sheet(item: $draft) { value in
            ItemEditor(initial: value.text, isNew: value.itemID == nil) { text in
                try GatherStore.shared.saveItem(listID: listID, itemID: value.itemID, text: text)
                model.refresh()
            }
        }
        .alert("Rename list", isPresented: $showRename) {
            TextField("List name", text: $name)
            Button("Save") { model.perform { try GatherStore.shared.renameList(listID, name: name) } }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete this thought?", isPresented: Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } }), titleVisibility: .visible) {
            Button("Delete thought", role: .destructive) {
                if let item = deletion { model.perform { try GatherStore.shared.deleteItem(listID: listID, itemID: item.id) } }
                deletion = nil
            }
        }
    }
}

struct ItemEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @State private var error: String?
    @State private var showDiscard = false
    @FocusState private var focused: Bool
    let initial: String
    let isNew: Bool
    let save: (String) throws -> Void
    init(initial: String, isNew: Bool, save: @escaping (String) throws -> Void) {
        self.initial = initial; self.isNew = isNew; self.save = save; _text = State(initialValue: initial)
    }
    var body: some View {
        NavigationStack {
            TextEditor(text: $text).padding().focused($focused)
                .accessibilityLabel("Thought text")
                .navigationTitle(isNew ? "New thought" : "Edit thought")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { if text == initial { dismiss() } else { showDiscard = true } }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            do { try save(text); dismiss() } catch { self.error = error.localizedDescription }
                        }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .alert("Couldn’t save", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                    Button("OK") { error = nil }
                } message: { Text(error ?? "") }
                .confirmationDialog("Discard your changes?", isPresented: $showDiscard, titleVisibility: .visible) {
                    Button("Discard", role: .destructive) { dismiss() }
                }
        }.interactiveDismissDisabled(text != initial).onAppear { focused = true }
    }
}

struct VoiceHelpView: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section("Start with Siri") {
                    Text("Say ‘Capture with array.’ When Siri asks what to capture, say:")
                    Text("‘Add a neighborhood tool library to my list Business Ideas.’").font(.headline)
                    Text("Create the list first. array accepts small name variations, but won’t guess between close matches.")
                }
                Section("Listen for confirmation") {
                    Text("‘Added neighborhood tool library to Business Ideas.’ Confirmation means the iPhone saved it.")
                    Text("If you don’t hear confirmation, check the list before repeating your request.")
                }
                Section("From your Watch") {
                    Text("Install and open the array Watch companion once. Keep your iPhone nearby. Use Siri, or open array on the Watch and dictate into its capture field.")
                }
                Section("Your data") {
                    Text("Lists are stored on your iPhone. No array account or server is involved. Siri and system dictation use Apple’s services and settings. Deleting the app can delete its data.")
                }
            }.navigationTitle("Voice capture").toolbar { Button("Done") { dismiss() } }
        }
    }
}

import AppKit
import SwiftUI

struct HistoryView: View {
    @ObservedObject var store: ClipboardStore
    @State private var searchText: String = ""
    @State private var selectedKind: ClipboardItemKind? = nil
    @State private var selectedIndex: Int = 0
    @FocusState private var searchFocused: Bool
    var onPick: (ClipboardItem) -> Void
    var onClose: () -> Void

    private var filteredItems: [ClipboardItem] {
        var items = store.items
        if let kind = selectedKind {
            items = items.filter { $0.kind == kind }
        }
        if !searchText.isEmpty {
            let needle = searchText.lowercased()
            items = items.filter {
                $0.content.lowercased().contains(needle) ||
                ($0.sourceApp?.lowercased().contains(needle) ?? false)
            }
        }
        return items
    }

    private var selectedItem: ClipboardItem? {
        guard !filteredItems.isEmpty else { return nil }
        let idx = min(max(0, selectedIndex), filteredItems.count - 1)
        return filteredItems[idx]
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 0) {
                itemList
                if let sel = selectedItem {
                    Divider()
                    PreviewPane(item: sel)
                        .frame(width: 320)
                }
            }
        }
        .frame(width: selectedItem != nil ? 820 : 500, height: 480)
        .background(VisualEffectBlur())
        .onChange(of: searchText) { _, _ in selectedIndex = 0 }
        .onChange(of: selectedKind) { _, _ in selectedIndex = 0 }
        .onChange(of: filteredItems.count) { _, count in
            if selectedIndex >= count { selectedIndex = max(0, count - 1) }
        }
        .onAppear {
            selectedIndex = 0
            searchFocused = true
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                TextField("Search clipboard history…", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .focused($searchFocused)
                    .onSubmit { activateSelected() }
                    .onKeyPress(.upArrow) {
                        moveSelection(by: -1)
                        return .handled
                    }
                    .onKeyPress(.downArrow) {
                        moveSelection(by: 1)
                        return .handled
                    }
                if !searchText.isEmpty {
                    Button(action: { searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.gray.opacity(0.15))
            .cornerRadius(8)

            HStack(spacing: 6) {
                kindChip(nil, label: "All", systemImage: "tray.full")
                kindChip(.text, label: "Text", systemImage: "text.alignleft")
                kindChip(.image, label: "Images", systemImage: "photo")
                kindChip(.link, label: "Links", systemImage: "link")
                kindChip(.file, label: "Files", systemImage: "doc")
                Spacer()
                Text("\(filteredItems.count) / 100")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 32) // leave room for native titlebar traffic lights
        .padding(.bottom, 12)
    }

    private func kindChip(_ kind: ClipboardItemKind?, label: String, systemImage: String) -> some View {
        let isSelected = selectedKind == kind
        return Button(action: { selectedKind = kind }) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 10))
                Text(label)
                    .font(.system(size: 11))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(isSelected ? Color.accentColor : Color.gray.opacity(0.15))
            .foregroundColor(isSelected ? .white : .primary)
            .cornerRadius(6)
        }
        .buttonStyle(.plain)
    }

    private var itemList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                        ItemRow(
                            item: item,
                            isSelected: index == selectedIndex,
                            onSelect: { selectedIndex = index },
                            onActivate: { onPick(item) },
                            onPin: { try? store.togglePin(item) },
                            onDelete: { try? store.delete(item) }
                        )
                        .id(item.id)
                    }
                }
                .padding(8)
            }
            .frame(width: 500)
            .onChange(of: selectedIndex) { _, newIndex in
                if newIndex < filteredItems.count {
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo(filteredItems[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }

    private func moveSelection(by delta: Int) {
        let count = filteredItems.count
        guard count > 0 else { return }
        selectedIndex = max(0, min(count - 1, selectedIndex + delta))
    }

    private func activateSelected() {
        if let item = selectedItem {
            onPick(item)
        }
    }
}

struct ItemRow: View {
    let item: ClipboardItem
    let isSelected: Bool
    let onSelect: () -> Void
    let onActivate: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            thumbnail
                .frame(width: 44, height: 44)
                .clipped()
                .cornerRadius(6)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.displayTitle)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    Image(systemName: kindIcon)
                        .font(.system(size: 9))
                    Text(kindLabel)
                        .font(.system(size: 10))
                    if let app = item.sourceApp {
                        Text("· \(app)")
                            .font(.system(size: 10))
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(relativeDate)
                        .font(.system(size: 10))
                }
                .foregroundColor(.secondary)
            }
            if item.pinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 10))
                    .foregroundColor(.accentColor)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(isSelected ? Color.accentColor.opacity(0.18) : Color.clear)
        .cornerRadius(6)
        .contentShape(Rectangle())
        // Single click pastes — Windows-style. No double-click or "select first" step.
        .onTapGesture { onActivate() }
        .onHover { hovering in
            if hovering { onSelect() }
        }
        .contextMenu {
            Button("Paste") { onActivate() }
            Button(item.pinned ? "Unpin" : "Pin") { onPin() }
            Divider()
            Button("Delete", role: .destructive) { onDelete() }
        }
    }

    @ViewBuilder
    private var thumbnail: some View {
        if item.kind == .image, let path = item.previewPath, let nsImage = NSImage(contentsOfFile: path) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            ZStack {
                Color.gray.opacity(0.15)
                Image(systemName: kindIcon)
                    .font(.system(size: 18))
                    .foregroundColor(.secondary)
            }
        }
    }

    private var kindIcon: String {
        switch item.kind {
        case .text: return "text.alignleft"
        case .image: return "photo"
        case .file: return "doc"
        case .link: return "link"
        case .color: return "paintpalette"
        }
    }

    private var kindLabel: String {
        switch item.kind {
        case .text: return "Text"
        case .image: return item.isScreenshot ? "Screenshot" : "Image"
        case .file: return "File"
        case .link: return "Link"
        case .color: return "Color"
        }
    }

    private var relativeDate: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: item.createdAt, relativeTo: Date())
    }
}

struct PreviewPane: View {
    let item: ClipboardItem

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if item.kind == .image, let path = item.previewPath, let nsImage = NSImage(contentsOfFile: path) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: 280)
            } else {
                ScrollView {
                    Text(item.content)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(maxHeight: 280)
            }

            VStack(alignment: .leading, spacing: 4) {
                if let app = item.sourceApp {
                    Label(app, systemImage: "app.dashed")
                        .font(.system(size: 11))
                }
                Label(item.createdAt.formatted(date: .abbreviated, time: .shortened),
                      systemImage: "clock")
                    .font(.system(size: 11))
                if item.kind == .image, let path = item.previewPath {
                    Label(path, systemImage: "folder")
                        .font(.system(size: 10))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            .foregroundColor(.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct VisualEffectBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

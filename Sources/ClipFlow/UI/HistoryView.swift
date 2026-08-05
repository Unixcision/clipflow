import AppKit
import ImageIO
import SwiftUI

// MARK: - Layout constants

private enum Layout {
    static let listWidth: CGFloat = 452
    static let previewWidth: CGFloat = 348
    static let windowWidth: CGFloat = listWidth + previewWidth
    static let windowHeight: CGFloat = 540
    /// Tahoe-sized window corner. Matches the system's floating-panel radius.
    static let windowCorner: CGFloat = 26
    static let rowCorner: CGFloat = 10
    static let thumbCorner: CGFloat = 7
}

/// Surface tints.
///
/// Built on `.primary` rather than fixed white alphas so they invert with the
/// appearance: dark ink over a light panel, light over a dark one. Hardcoding
/// white worked only while the panel was pinned to dark, and left every
/// separator and selection invisible the moment it wasn't.
///
/// The values stay low on purpose — an accent-tinted selection at the contrast
/// the first version used read as a bright blue slab.
private enum Tone {
    static let rowSelected = Color.primary.opacity(0.10)
    static let rowSelectedBorder = Color.primary.opacity(0.13)
    static let rowHover = Color.primary.opacity(0.05)
    static let chipIdle = Color.primary.opacity(0.08)
    static let hairline = Color.primary.opacity(0.10)
    static let panelBorder = Color.primary.opacity(0.12)
    static let wellBackground = Color.primary.opacity(0.05)
}

// MARK: - Thumbnail cache

/// Decoding the PNG off disk on every redraw made the list stutter while
/// navigating. ImageIO gives us a downsampled thumbnail and NSCache keeps it.
enum ThumbnailCache {
    private static let cache: NSCache<NSString, NSImage> = {
        let c = NSCache<NSString, NSImage>()
        c.countLimit = 240
        return c
    }()

    static func image(atPath path: String, maxPixel: CGFloat) -> NSImage? {
        let key = "\(path)@\(Int(maxPixel))" as NSString
        if let hit = cache.object(forKey: key) { return hit }

        let url = URL(fileURLWithPath: path) as CFURL
        guard let source = CGImageSourceCreateWithURL(url, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        let image = NSImage(cgImage: cgImage,
                            size: NSSize(width: cgImage.width, height: cgImage.height))
        cache.setObject(image, forKey: key)
        return image
    }
}

// MARK: - History view

struct HistoryView: View {
    @ObservedObject var store: ClipboardStore
    @State private var searchText: String = ""
    @State private var selectedKind: ClipboardItemKind? = nil
    @State private var selectedIndex: Int = 0
    /// Set only by keyboard navigation. Hovering must never write here — that
    /// is what used to make the list scroll away under the pointer.
    @State private var scrollTarget: String? = nil
    /// Last known real cursor position, used to tell a genuine mouse move apart
    /// from a hover callback fired because the list scrolled under a still cursor.
    @State private var lastMouseLocation: NSPoint = .zero
    @FocusState private var searchFocused: Bool
    @Namespace private var glassNamespace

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
                ($0.sourceApp?.lowercased().contains(needle) ?? false) ||
                // Screenshots are searchable by what they say, not just by
                // their filename.
                ($0.ocrText?.lowercased().contains(needle) ?? false)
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
            hairline
            HStack(spacing: 0) {
                itemList
                hairline
                previewPane
                    .frame(width: Layout.previewWidth)
            }
            hairline
            footer
        }
        // Fixed size: the old build resized the window whenever the selection
        // appeared or vanished, which made the whole panel jump.
        .frame(width: Layout.windowWidth, height: Layout.windowHeight)
        // Liquid Glass as the surface, not a visual-effect view. A blur takes
        // its light/dark cue from the appearance, so the panel was either a
        // pale slab over a dark terminal or a grey one over a light window,
        // depending on which way it was pinned. Glass refracts whatever is
        // actually behind it, so it darkens over dark content on its own.
        .glassEffect(.regular, in: .rect(cornerRadius: Layout.windowCorner))
        .clipShape(RoundedRectangle(cornerRadius: Layout.windowCorner, style: .continuous))
        .onExitCommand { onClose() }
        .onChange(of: searchText) { _, _ in resetSelection() }
        .onChange(of: selectedKind) { _, _ in resetSelection() }
        .onChange(of: filteredItems.count) { _, count in
            if selectedIndex >= count { selectedIndex = max(0, count - 1) }
        }
        .onAppear {
            selectedIndex = 0
            searchFocused = true
            lastMouseLocation = NSEvent.mouseLocation
        }
    }

    private var hairline: some View {
        Rectangle()
            .fill(Tone.hairline)
            .frame(width: nil, height: 0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack(spacing: 11) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)

                TextField(L10n.searchPlaceholder, text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 19, weight: .regular))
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
                    .onKeyPress(.escape) {
                        if searchText.isEmpty {
                            onClose()
                        } else {
                            withAnimation(.smooth(duration: 0.2)) { searchText = "" }
                        }
                        return .handled
                    }

                if !searchText.isEmpty {
                    Button {
                        withAnimation(.smooth(duration: 0.2)) { searchText = "" }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity.combined(with: .scale(scale: 0.7)))
                }
            }

            HStack(spacing: 7) {
                HStack(spacing: 7) {
                    kindChip(nil, label: L10n.filterAll, systemImage: "square.stack.3d.up")
                    kindChip(.text, label: L10n.filterText, systemImage: "text.alignleft")
                    kindChip(.image, label: L10n.filterImages, systemImage: "photo")
                    kindChip(.link, label: L10n.filterLinks, systemImage: "link")
                    kindChip(.file, label: L10n.filterFiles, systemImage: "doc")
                }
                Spacer(minLength: 8)
                if store.items.contains(where: \.pinned) {
                    Label("\(store.items.count(where: \.pinned))", systemImage: "pin.fill")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private func kindChip(_ kind: ClipboardItemKind?, label: String, systemImage: String) -> some View {
        let isSelected = selectedKind == kind
        return Button {
            withAnimation(.smooth(duration: 0.3)) { selectedKind = kind }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 10, weight: .semibold))
                Text(label)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
            }
            // White on the tinted chip in both appearances — `.primary` would
            // turn black over the accent fill under a light appearance.
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background {
                // Solid shapes, not glass. The panel itself is glass now, and
                // glass cannot sample glass — stacking them was both against
                // Apple's guidance and expensive enough to make switching
                // filters stutter. matchedGeometry slides the active pill
                // between chips for a fraction of the cost.
                ZStack {
                    Capsule().fill(Tone.chipIdle)
                    if isSelected {
                        Capsule()
                            .fill(Color.accentColor.opacity(0.85))
                            .matchedGeometryEffect(id: "activeChip", in: glassNamespace)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: List

    private var itemList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(Array(filteredItems.enumerated()), id: \.element.id) { index, item in
                        ItemRow(
                            item: item,
                            isSelected: index == selectedIndex,
                            onHover: { hoverSelect(index) },
                            onActivate: { onPick(item) },
                            onPin: { try? store.togglePin(item) },
                            onDelete: { try? store.delete(item) },
                            onCopyText: {
                                if let text = item.ocrText {
                                    store.copyTextToPasteboard(text)
                                    onClose()
                                }
                            }
                        )
                        .id(item.id)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 8)
            }
            .scrollEdgeEffectStyle(.soft, for: .all)
            .frame(width: Layout.listWidth)
            .overlay {
                if filteredItems.isEmpty { emptyState }
            }
            // Only keyboard navigation writes scrollTarget, so the scroll view
            // can no longer be driven by the pointer.
            .onChange(of: scrollTarget) { _, target in
                guard let target else { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    proxy.scrollTo(target, anchor: .center)
                }
                scrollTarget = nil
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if !searchText.isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else if selectedKind != nil {
            ContentUnavailableView(
                L10n.emptyKindTitle,
                systemImage: "tray",
                description: Text(L10n.emptyKindBody)
            )
        } else {
            ContentUnavailableView(
                L10n.emptyClipboardTitle,
                systemImage: "doc.on.clipboard",
                description: Text(L10n.emptyClipboardBody)
            )
        }
    }

    // MARK: Preview

    @ViewBuilder
    private var previewPane: some View {
        if let item = selectedItem {
            PreviewPane(
                item: item,
                onCopyText: { text in
                    store.copyTextToPasteboard(text)
                    onClose()
                },
                recognizeText: { await store.recognizeText(for: $0) }
            )
            .id(item.id)
            .transition(.opacity)
        } else {
            ContentUnavailableView(
                L10n.nothingSelected,
                systemImage: "sidebar.right"
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 14) {
            HStack(spacing: 14) {
                keyHint("↑↓", L10n.navigate)
                keyHint("↩", L10n.paste)
                keyHint("esc", L10n.close)
            }
            Spacer()
            Text(L10n.countOf(filteredItems.count, store.items.count))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }

    private func keyHint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 5) {
            Text(key)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(minWidth: 13)
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Tone.chipIdle)
                )
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: Selection

    /// Hover-to-select, but only when the pointer actually moved.
    ///
    /// SwiftUI also fires `onHover` when rows slide underneath a stationary
    /// cursor (keyboard navigation, scroll wheel). Acting on those callbacks is
    /// what made the selection — and with it the scroll position — run away.
    private func hoverSelect(_ index: Int) {
        let location = NSEvent.mouseLocation
        let moved = abs(location.x - lastMouseLocation.x) > 0.5
            || abs(location.y - lastMouseLocation.y) > 0.5
        guard moved else { return }
        lastMouseLocation = location
        guard index != selectedIndex, index < filteredItems.count else { return }
        selectedIndex = index
    }

    private func moveSelection(by delta: Int) {
        let count = filteredItems.count
        guard count > 0 else { return }
        let newIndex = max(0, min(count - 1, selectedIndex + delta))
        guard newIndex != selectedIndex else { return }
        selectedIndex = newIndex
        scrollTarget = filteredItems[newIndex].id
    }

    private func resetSelection() {
        selectedIndex = 0
        scrollTarget = filteredItems.first?.id
    }

    private func activateSelected() {
        if let item = selectedItem {
            onPick(item)
        }
    }
}

// MARK: - Row

struct ItemRow: View {
    let item: ClipboardItem
    let isSelected: Bool
    let onHover: () -> Void
    let onActivate: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void
    let onCopyText: () -> Void

    @State private var isHovering = false

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()

    var body: some View {
        HStack(spacing: 11) {
            thumbnail
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: Layout.thumbCorner, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Layout.thumbCorner, style: .continuous)
                        .strokeBorder(Tone.hairline, lineWidth: 0.5)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayTitle)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(2)
                    .truncationMode(.tail)
                    .multilineTextAlignment(.leading)
                    .foregroundStyle(.primary)

                HStack(spacing: 5) {
                    Text(kindLabel)
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Tone.chipIdle))
                    if let app = item.sourceApp {
                        Text(app)
                            .font(.system(size: 10))
                            .lineLimit(1)
                    }
                    if item.hasRecognizedText {
                        Image(systemName: "text.viewfinder")
                            .font(.system(size: 9))
                            .help(L10n.recognizedText)
                    }
                    Spacer(minLength: 4)
                    Text(Self.relativeFormatter.localizedString(for: item.createdAt, relativeTo: .now))
                        .font(.system(size: 10))
                }
                .foregroundStyle(.secondary)
            }

            if item.pinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background {
            RoundedRectangle(cornerRadius: Layout.rowCorner, style: .continuous)
                .fill(rowFill)
                .overlay {
                    RoundedRectangle(cornerRadius: Layout.rowCorner, style: .continuous)
                        .strokeBorder(isSelected ? Tone.rowSelectedBorder : .clear, lineWidth: 0.5)
                }
        }
        .contentShape(RoundedRectangle(cornerRadius: Layout.rowCorner, style: .continuous))
        // Single click pastes — Windows-style. No double-click or "select first" step.
        .onTapGesture { onActivate() }
        .onHover { hovering in
            isHovering = hovering
            if hovering { onHover() }
        }
        .contextMenu {
            Button(L10n.paste) { onActivate() }
            if item.hasRecognizedText {
                Button(L10n.copyText, systemImage: "text.viewfinder") { onCopyText() }
            }
            Button(item.pinned ? L10n.unpin : L10n.pin,
                   systemImage: item.pinned ? "pin.slash" : "pin") { onPin() }
            Divider()
            Button(L10n.delete, systemImage: "trash", role: .destructive) { onDelete() }
        }
    }

    private var rowFill: Color {
        if isSelected { return Tone.rowSelected }
        if isHovering { return Tone.rowHover }
        return .clear
    }

    @ViewBuilder
    private var thumbnail: some View {
        if item.kind == .image,
           let path = item.previewPath,
           let nsImage = ThumbnailCache.image(atPath: path, maxPixel: 96) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: Layout.thumbCorner, style: .continuous)
                    .fill(Tone.chipIdle)
                Image(systemName: kindIcon)
                    .font(.system(size: 16, weight: .light))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var kindIcon: String {
        switch item.kind {
        case .text: return "text.alignleft"
        case .image: return item.isScreenshot ? "camera.viewfinder" : "photo"
        case .file: return "doc"
        case .link: return "link"
        case .color: return "paintpalette"
        }
    }

    private var kindLabel: String {
        switch item.kind {
        case .text: return L10n.kindText
        case .image: return item.isScreenshot ? L10n.kindScreenshot : L10n.kindImage
        case .file: return L10n.kindFile
        case .link: return L10n.kindLink
        case .color: return L10n.kindColor
        }
    }
}

// MARK: - Preview pane

struct PreviewPane: View {
    let item: ClipboardItem
    var onCopyText: (String) -> Void = { _ in }
    var recognizeText: (ClipboardItem) async -> String? = { _ in nil }

    @State private var recognized: String?
    @State private var isScanning = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            preview

            if item.kind == .image {
                recognizedTextSection
            }

            VStack(alignment: .leading, spacing: 7) {
                if let app = item.sourceApp {
                    metaRow("app.dashed", app)
                }
                metaRow("clock", item.createdAt.formatted(date: .abbreviated, time: .shortened))
                if item.kind == .image, let path = item.previewPath {
                    metaRow("folder", path)
                } else {
                    metaRow("textformat.size", L10n.characterCount(item.content.count))
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { recognized = item.ocrText }
        .onChange(of: item.id) { _, _ in
            recognized = item.ocrText
            isScanning = false
        }
        .onChange(of: item.ocrText) { _, new in
            // The background pass finished while this item was on screen.
            if recognized == nil { recognized = new }
        }
    }

    // MARK: Recognised text

    @ViewBuilder
    private var recognizedTextSection: some View {
        let text = recognized ?? item.ocrText

        if let text, !text.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label(L10n.recognizedText, systemImage: "text.viewfinder")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        onCopyText(text)
                    } label: {
                        Label(L10n.copyText, systemImage: "doc.on.doc")
                            .font(.system(size: 10, weight: .medium))
                    }
                    .buttonStyle(.borderless)
                }

                ScrollView {
                    Text(text)
                        .font(.system(size: 11))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(9)
                }
                .frame(maxHeight: 110)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Tone.wellBackground)
                )
            }
        } else if isScanning {
            Label(L10n.scanningText, systemImage: "text.viewfinder")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        } else {
            Button {
                scan()
            } label: {
                Label(L10n.copyText, systemImage: "text.viewfinder")
                    .font(.system(size: 10, weight: .medium))
            }
            .buttonStyle(.borderless)
        }
    }

    private func scan() {
        isScanning = true
        let target = item
        Task {
            let text = await recognizeText(target)
            await MainActor.run {
                isScanning = false
                recognized = text
                if let text { onCopyText(text) }
            }
        }
    }

    @ViewBuilder
    private var preview: some View {
        if item.kind == .image,
           let path = item.previewPath,
           let nsImage = ThumbnailCache.image(atPath: path, maxPixel: 900) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: 300)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Tone.hairline, lineWidth: 0.5)
                )
        } else {
            ScrollView {
                Text(item.content)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(12)
            }
            .frame(maxHeight: 300)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Tone.wellBackground)
            )
            .scrollEdgeEffectStyle(.soft, for: .all)
        }
    }

    private func metaRow(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 10))
                .frame(width: 13)
            Text(text)
                .font(.system(size: 11))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .foregroundStyle(.secondary)
    }
}


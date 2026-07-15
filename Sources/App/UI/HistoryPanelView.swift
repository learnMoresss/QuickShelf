import AppKit
import SwiftUI

struct HistoryPanelView: View {
    @ObservedObject var model: AppModel
    let controller: HistoryPanelController
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.45)
            content
            Divider().opacity(0.45)
            footer
        }
        .frame(width: 520, height: 560)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(.white.opacity(0.16), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .onReceive(NotificationCenter.default.publisher(for: .quickShelfPanelDidShow)) { _ in
            searchFocused = true
        }
        .overlay(alignment: .bottom) {
            if let notice = model.notice {
                Text(notice)
                    .font(.callout.weight(.medium))
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(radius: 12, y: 5)
                    .padding(.bottom, 48)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            BrandMark(size: 32)
            VStack(alignment: .leading, spacing: 0) {
                Text("QuickShelf").font(.system(size: 16, weight: .semibold, design: .rounded))
                Text(model.capturePaused ? "采集已暂停" : "剪贴板历史")
                    .font(.caption).foregroundStyle(model.capturePaused ? .orange : .secondary)
            }
            Spacer()
            TextField("搜索历史", text: $model.searchText)
                .textFieldStyle(.roundedBorder)
                .frame(width: 205)
                .focused($searchFocused)
            Button {
                model.capturePaused.toggle()
            } label: {
                Image(systemName: model.capturePaused ? "play.fill" : "pause.fill")
            }
            .buttonStyle(.plain)
            .help(model.capturePaused ? "继续采集" : "暂停采集")
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
    }

    @ViewBuilder private var content: some View {
        if model.items.isEmpty {
            VStack(spacing: 14) {
                Image(systemName: model.searchText.isEmpty ? "tray" : "magnifyingglass")
                    .font(.system(size: 36, weight: .light)).foregroundStyle(.tertiary)
                Text(model.searchText.isEmpty ? "复制内容后会出现在这里" : "没有匹配的历史记录")
                    .font(.headline).foregroundStyle(.secondary)
                if model.searchText.isEmpty {
                    Text("支持文字、图片和 Finder 文件")
                        .font(.callout).foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                            HistoryRow(item: item, number: index + 1,
                                       isSelected: model.selectedID == item.id,
                                       model: model)
                                .id(item.id)
                                .onTapGesture {
                                    model.selectedID = item.id
                                    AppServices.shared.paste(item)
                                }
                        }
                    }
                    .padding(10)
                }
                .onChange(of: model.selectedID) { id in
                    if let id { withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(id, anchor: .center) } }
                }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            Label("↑↓ 选择", systemImage: "arrow.up.arrow.down")
            Text("↩︎ 粘贴")
            Text("⇧↩︎ 纯文本")
            Text("esc 关闭")
            Spacer()
            Button("清除未固定") { model.clearUnpinned() }
                .buttonStyle(.plain).foregroundStyle(.secondary)
        }
        .font(.caption)
        .foregroundStyle(.tertiary)
        .padding(.horizontal, 16).frame(height: 42)
    }
}

private struct HistoryRow: View {
    let item: ClipboardItemRecord
    let number: Int
    let isSelected: Bool
    @ObservedObject var model: AppModel
    @State private var hovered = false

    var body: some View {
        HStack(spacing: 12) {
            preview
            VStack(alignment: .leading, spacing: 5) {
                Text(item.preview.isEmpty ? item.clipboardKind.label : item.preview)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(item.clipboardKind == .text ? 2 : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 7) {
                    Text(item.sourceAppName ?? "未知来源")
                    Text("·")
                    Text(item.date, style: .relative)
                    if item.copyCount > 1 { Text("· \(item.copyCount) 次") }
                }
                .font(.caption).foregroundStyle(.tertiary)
            }
            if number <= 9 && !hovered {
                Text("\(number)").font(.caption.monospacedDigit()).foregroundStyle(.tertiary)
                    .frame(width: 20, height: 20).background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
            } else if hovered {
                Button { model.togglePin(item) } label: {
                    Image(systemName: item.isPinned ? "pin.fill" : "pin")
                }.buttonStyle(.plain).help(item.isPinned ? "取消固定" : "固定")
                Button { model.delete(item) } label: { Image(systemName: "trash") }
                    .buttonStyle(.plain).help("删除")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .background(isSelected ? Color.accentColor.opacity(0.16) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(alignment: .leading) {
            if isSelected { Capsule().fill(Color.accentColor).frame(width: 3).padding(.vertical, 9) }
        }
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.clipboardKind.label)，\(item.preview)")
    }

    @ViewBuilder private var preview: some View {
        if item.clipboardKind == .image,
           let image = AppServices.shared.model.previewImage(for: item) {
            Image(nsImage: image).resizable().scaledToFill()
                .frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 9))
        } else {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isSelected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.06))
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: item.isPinned ? "pin.fill" : item.clipboardKind.symbolName)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                }
        }
    }
}

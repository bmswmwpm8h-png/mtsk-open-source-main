import SwiftUI

struct ReaderDialogueHighlightControls: View {
    private enum Scope: Hashable {
        case global, book
    }

    @ObservedObject var preferences: ReaderPreferencesStore
    let bookID: String
    let theme: ReaderThemeOption
    @State private var scope: Scope

    init(preferences: ReaderPreferencesStore, bookID: String, theme: ReaderThemeOption) {
        self.preferences = preferences
        self.bookID = bookID
        self.theme = theme
        _scope = State(initialValue: preferences.hasDialogueHighlightOverride(for: bookID) ? .book : .global)
    }

    var body: some View {
        let editingScope = scope
        let settings = settings(in: editingScope)
        let hasOverride = preferences.hasDialogueHighlightOverride(for: bookID)
        let swatches = settings.mode == .solid ? settings.colors.prefix(1) : settings.colors[...]
        return VStack(spacing: 4) {
            Picker(selection: $scope) {
                Text("全局默认", tableName: "DialogueHighlight").tag(Scope.global)
                Text("本书", tableName: "DialogueHighlight").tag(Scope.book)
            } label: {
                Text("对话高亮范围", tableName: "DialogueHighlight")
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("reader.dialogueHighlight.scope")

            if editingScope == .global {
                scopeHint(Text("未单独设置的书籍使用此设置", tableName: "DialogueHighlight"))
            } else if !hasOverride {
                scopeHint(Text("跟随全局"))
            }

            Toggle(isOn: Binding(
                get: { settings.enabled },
                set: { enabled in update(in: editingScope) { $0.enabled = enabled } }
            )) {
                if editingScope == .global {
                    Text("开启全局对话高亮", tableName: "DialogueHighlight")
                } else {
                    Text("本书开启对话高亮")
                }
            }
            .toggleStyle(.switch)
            .tint(ReaderSettingsStyle.accent)
            .padding(.vertical, 6)
            .accessibilityIdentifier("reader.dialogueHighlight.enabled")

            if editingScope == .book && hasOverride {
                Button {
                    preferences.clearDialogueHighlightOverride(for: bookID)
                } label: {
                    Text("本书跟随全局", tableName: "DialogueHighlight")
                        .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("reader.dialogueHighlight.inherit")
            }

            if settings.enabled {
                Toggle("同时着色引号", isOn: Binding(
                    get: { settings.includesQuotationMarks },
                    set: { enabled in update(in: editingScope) { $0.includesQuotationMarks = enabled } }
                ))
                .toggleStyle(.switch)
                .tint(ReaderSettingsStyle.accent)
                .accessibilityIdentifier("reader.dialogueHighlight.includesQuotationMarks")

                Picker(selection: Binding(
                    get: { settings.mode },
                    set: { mode in update(in: editingScope) { $0.mode = mode } }
                )) {
                    Text("单色", tableName: "DialogueHighlight").tag(ReaderDialogueHighlightSettings.Mode.solid)
                    Text("逐句换色", tableName: "DialogueHighlight").tag(ReaderDialogueHighlightSettings.Mode.alternating)
                    Text("混合色", tableName: "DialogueHighlight").tag(ReaderDialogueHighlightSettings.Mode.mixed)
                    Text("渐变色", tableName: "DialogueHighlight").tag(ReaderDialogueHighlightSettings.Mode.gradient)
                } label: {
                    Text("配色方式", tableName: "DialogueHighlight")
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("reader.dialogueHighlight.mode")

                preview(for: settings)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    .background(theme.fallbackBackgroundColor, in: RoundedRectangle(cornerRadius: 6))
                ForEach(swatches.indices, id: \.self) { index in
                    colorRow(at: index, settings: settings, scope: editingScope)
                }
                if settings.mode != .solid {
                    Button {
                        update(in: editingScope) { $0.addColor() }
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle")
                            Text("添加颜色", tableName: "DialogueHighlight")
                        }
                    }
                    .buttonStyle(.borderless)
                    .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                    .accessibilityIdentifier("reader.dialogueHighlight.add")
                }
            }
        }
        .appChromeFont(size: 14)
        .foregroundStyle(ReadingChromeStyle.onChrome(0.88))
        .onChangeCompat(of: bookID) { id in
            scope = preferences.hasDialogueHighlightOverride(for: id) ? .book : .global
        }
    }

    private func scopeHint(_ text: Text) -> some View {
        text
            .appChromeFont(size: 12)
            .foregroundStyle(ReadingChromeStyle.onChrome(0.65))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func preview(for settings: ReaderDialogueHighlightSettings) -> Text {
        let sample = NSMutableAttributedString(
            string: String(localized: "“山间有风。”“月亮出来了。”", table: "DialogueHighlight"),
            attributes: [.foregroundColor: UIColor(theme.textColor)]
        )
        ReaderDialogueHighlightRenderer.apply(to: sample, settings: settings)
        return Text(AttributedString(sample))
    }

    private func colorRow(at index: Int, settings: ReaderDialogueHighlightSettings, scope: Scope) -> some View {
        let label = settings.mode == .solid ? Text("高亮颜色") : Text("颜色 \(index + 1)", tableName: "DialogueHighlight")
        return HStack {
            label.accessibilityHidden(true)
            Spacer()
            ColorPicker(selection: colorSelection(at: index, scope: scope), supportsOpacity: false) { label }
                .labelsHidden()
                .frame(width: 44, height: 44)
                .accessibilityValue(Text(verbatim: "#\(settings.colors[index])"))
                .accessibilityIdentifier(index == 0 ? "reader.dialogueHighlight.color" : "reader.dialogueHighlight.color.\(index)")
            if settings.mode != .solid && settings.colors.count > 2 {
                Button {
                    update(in: scope) { $0.removeColor(at: index) }
                } label: {
                    Image(systemName: "minus.circle").frame(width: 40, height: 40)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("移除颜色 \(index + 1)", tableName: "DialogueHighlight"))
                .accessibilityIdentifier("reader.dialogueHighlight.remove.\(index)")
            }
        }
        .frame(minHeight: 40)
    }

    private func settings(in scope: Scope) -> ReaderDialogueHighlightSettings {
        scope == .global ? preferences.globalDialogueHighlight : preferences.dialogueHighlight(for: bookID)
    }

    private func update(in scope: Scope, _ edit: (inout ReaderDialogueHighlightSettings) -> Void) {
        var value = settings(in: scope)
        edit(&value)
        if scope == .global {
            preferences.setGlobalDialogueHighlight(value)
        } else {
            preferences.setDialogueHighlight(value, for: bookID)
        }
    }

    private func colorSelection(at index: Int, scope: Scope) -> Binding<CGColor> {
        Binding(
            get: {
                let colors = settings(in: scope).colors
                return ReaderAppearanceColor.uiColor(colors.indices.contains(index) ? colors[index] : colors[0]).cgColor
            },
            set: { selected in
                guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
                      let color = selected.converted(to: colorSpace, intent: .defaultIntent, options: nil) else { return }
                let hex = ReaderAppearanceColor.hex(UIColor(cgColor: color))
                update(in: scope) { $0.setColor(hex, at: index) }
            }
        )
    }
}

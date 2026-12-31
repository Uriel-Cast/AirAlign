// The recessed selector with a white pill, used for language and sound.

import SwiftUI

struct SettingsSegmented<Value: Hashable & Identifiable>: View {
    let options: [Value]
    let selection: Value
    /// Already localized.
    let title: (Value) -> String
    let identifier: (Value) -> String
    let onSelect: (Value) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pill

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 4))
            : AnyLayout(HStackLayout(spacing: 0))
        layout {
            ForEach(options) { option in
                segment(option)
            }
        }
        .padding(4)
        .background(AppColor.groundDeep, in: .rect(cornerRadius: 24))
        .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: selection)
    }

    private func segment(_ option: Value) -> some View {
        let isSelected = option == selection
        return Button {
            guard !isSelected else { return }
            onSelect(option)
        } label: {
            Text(verbatim: title(option))
                .appFont(.label)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isSelected ? AppColor.tagInk : AppColor.onGround)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(AppColor.tagFill)
                            .matchedGeometryEffect(id: "pill", in: pill)
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier(identifier(option))
    }
}

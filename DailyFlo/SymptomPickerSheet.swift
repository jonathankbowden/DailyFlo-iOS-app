import SwiftUI

/// Checklist of symptoms for a journal entry, opened from SELECT + on the
/// entry screen. Edits the binding live; DONE closes.
struct SymptomPickerSheet: View {
    @Binding var selection: [String]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Symptoms")
                    .font(.floSerif(size: 28))
                    .foregroundStyle(Color.black)
                Spacer()
                if !selection.isEmpty {
                    Button("CLEAR") {
                        FloHaptics.light()
                        selection = []
                    }
                    .font(.floInter(12, bold: true))
                    .foregroundStyle(Color.floInk)
                    .padding(.trailing, FloSpacing.md)
                }
                Button {
                    FloHaptics.success()
                    dismiss()
                } label: {
                    Text("DONE")
                        .font(.floInter(12, bold: true))
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 16)
                        .floButtonShape(height: 34)
                }
                .buttonStyle(.floPressed)
            }
            .padding(.horizontal, 30)
            .padding(.top, 28)
            .padding(.bottom, 16)

            FloHairline()

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(SymptomCatalog.sections) { section in
                        Text(section.title.uppercased())
                            .font(.floInter(12, bold: true))
                            .foregroundStyle(Color.black)
                            .padding(.horizontal, 30)
                            .padding(.top, 22)
                            .padding(.bottom, 6)

                        ForEach(section.symptoms, id: \.self) { symptom in
                            row(symptom)
                            FloHairline().padding(.leading, 30)
                        }
                    }
                }
                .padding(.bottom, FloSpacing.xl)
            }
            .scrollIndicators(.hidden)
        }
        .background(Color.floBackground.ignoresSafeArea())
        // The list is long (eight groups), so it opens full height.
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func row(_ symptom: String) -> some View {
        let isOn = selection.contains(symptom)
        return Button {
            FloHaptics.selection()
            if isOn {
                selection.removeAll { $0 == symptom }
            } else {
                // Keep the catalog's order so the entry reads consistently.
                let picked = Set(selection + [symptom])
                selection = SymptomCatalog.all.filter(picked.contains)
                    + selection.filter { !SymptomCatalog.all.contains($0) }
            }
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isOn ? Color.floDeepTeal : Color.floButtonFill)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(isOn ? Color.floDeepTeal : Color.floButtonEdge, lineWidth: 1)
                    if isOn {
                        FloIcon("checkmark", size: 14)
                            .foregroundStyle(Color.white)
                    }
                }
                .frame(width: 22, height: 22)

                Text(symptom)
                    .font(.floInter(16))
                    .foregroundStyle(Color.black)

                Spacer()
            }
            .padding(.horizontal, 30)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(symptom)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

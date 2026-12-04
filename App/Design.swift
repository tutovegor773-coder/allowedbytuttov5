import SwiftUI

// MARK: - Фон приложения

/// Красивый градиентный фон под выбранный стиль (Настройки → Оформление).
struct BackgroundView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let style = model.data.background
        ZStack {
            if style == .plain {
                Color(.systemGroupedBackground)
            } else {
                LinearGradient(colors: style.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle()
                    .fill(Color.white.opacity(0.20))
                    .frame(width: 320, height: 320)
                    .blur(radius: 60)
                    .offset(x: -120, y: -260)
                Circle()
                    .fill(style.colors[1].opacity(0.50))
                    .frame(width: 280, height: 280)
                    .blur(radius: 70)
                    .offset(x: 140, y: 260)
                // Лёгкая подложка, чтобы текст на любом фоне оставался читаемым.
                Color(.systemBackground).opacity(scheme == .dark ? 0.35 : 0.30)
            }
        }
        .ignoresSafeArea()
    }
}

/// Выбор фона из предложенных.
struct BackgroundPicker: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(AppBackground.allCases, id: \.self) { b in
                    let selected = model.data.background == b
                    Button {
                        withAnimation(.smooth) { model.data.background = b }
                    } label: {
                        VStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(LinearGradient(colors: b.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 64, height: 84)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(selected ? Color.primary : Color.clear, lineWidth: 3)
                                )
                                .overlay(alignment: .topTrailing) {
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(Color.white, b.accent)
                                            .padding(4)
                                    }
                                }
                            Text(b.title).font(.caption2).foregroundStyle(Color.primary)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
        }
    }
}

// MARK: - Стеклянная карточка

extension View {
    /// Полупрозрачная карточка со скруглением — единый стиль блоков приложения.
    func glassCard(cornerRadius: CGFloat = 18) -> some View {
        self
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.18), lineWidth: 1)
            )
    }
}

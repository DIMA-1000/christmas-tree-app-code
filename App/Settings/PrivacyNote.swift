import SwiftUI

/// Коротко о конфиденциальности и ссылка на полную страницу
struct PrivacyNote: View, Equatable {
    let text: String
    let link: String
    let theme: Theme

    var body: some View {
        VStack(spacing: 0) {
            Text(text).font(.footnote).foregroundStyle(theme.soft).frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14).padding(.top, 4)
            if let u = AppInfo.privacy {
                Link(destination: u) {
                    HStack(spacing: 5) { Image(systemName: "arrow.up.right.square"); Text(link).underline() }
                        .font(.footnote.weight(.semibold)).foregroundStyle(theme.mark).frame(minHeight: 40).contentShape(Rectangle())
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 14).padding(.bottom, 2)
            }
        }
    }
}

import SwiftUI

struct ChatInfoView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var sessionManager: SessionManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    let chat: RemoteChat

    @State private var members: [RemoteChatMember] = []
    @State private var memberLoadError: String?
    @State private var channelActionError: String?
    @State private var isLoadingMembers = false
    @State private var isUpdatingChannel = false
    @State private var channelIsSubscribed = false
    @State private var channelNotificationsEnabled = true

    private var theme: AppTheme {
        AppTheme(colorScheme: colorScheme, palette: store.palette)
    }

    private var presenceLabel: String {
        guard let peer = chat.peer else {
            return AppLocalization.string("Offline", language: store.language)
        }
        return peer.presenceLabel(language: store.language)
    }

    private var trimmedDescription: String? {
        guard let value = chat.description?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        return value
    }

    private var isGroupOrChannel: Bool {
        chat.type == "group" || chat.type == "branch"
    }

    private var showsMemberList: Bool {
        chat.type == "group" || (chat.type == "branch" && chat.isPrivate && channelIsSubscribed)
    }

    private var memberCountText: String {
        chat.type == "branch" ? "\(chat.subscriberCount)" : "\(chat.participantIDs.count)"
    }

    private var channelNotificationsBinding: Binding<Bool> {
        Binding(
            get: { channelNotificationsEnabled },
            set: { enabled in updateChannelNotifications(enabled) }
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                profileHeader
                detailsCard

                if chat.type == "branch" {
                    channelControls
                }

                if showsMemberList {
                    memberList
                }
            }
            .padding(20)
        }
        .background(theme.canvas.ignoresSafeArea())
        .navigationTitle("Информация о чате")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Закрыть") {
                    dismiss()
                }
            }
        }
        .onAppear {
            channelIsSubscribed = chat.isSubscribed
            channelNotificationsEnabled = chat.notificationsEnabled
        }
        .task(id: chat.id) {
            await loadMembers()
        }
    }

    private var profileHeader: some View {
        VStack(spacing: 10) {
            AvatarView(
                symbol: chat.symbol,
                name: chat.displayTitle,
                size: 88,
                isOnline: chat.isOnline
            )

            Text(chat.displayTitle)
                .font(.title2.weight(.bold))
                .foregroundColor(theme.text)
                .multilineTextAlignment(.center)

            directPeerDetails
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }

    @ViewBuilder
    private var directPeerDetails: some View {
        if chat.type == "direct", let peer = chat.peer {
            Text(presenceLabel)
                .font(.subheadline.weight(.medium))
                .foregroundColor(peer.isOnline ? theme.accent : theme.textMuted)

            Label("@\(peer.username)", systemImage: "at")
                .font(.subheadline)
                .foregroundColor(theme.textMuted)

            if !peer.activePlatforms.isEmpty {
                Label(
                    peer.activePlatforms.map(Self.platformName).joined(separator: " · "),
                    systemImage: "iphone.and.arrow.right"
                )
                .font(.caption)
                .foregroundColor(theme.textFaint)
                .multilineTextAlignment(.center)
            }
        }
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let description = trimmedDescription {
                infoRow(title: "Описание", value: description)
            }

            if isGroupOrChannel {
                infoRow(
                    title: chat.type == "branch" ? "Подписчики" : "Участники",
                    value: memberCountText
                )

                if let role = chat.currentRole, !role.isEmpty {
                    infoRow(title: "Ваша роль", value: role)
                }
            }

            if chat.type != "branch" {
                infoRow(
                    title: "Уведомления",
                    value: chat.notificationsEnabled ? "Включены" : "Выключены"
                )
            }

            infoRow(title: "Обои чата", value: chat.wallpaperID)
        }
        .padding(.horizontal, 16)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.borderSubtle, lineWidth: 1)
        )
    }

    private var channelControls: some View {
        VStack(spacing: 10) {
            if let error = channelActionError {
                Text(error)
                    .font(.footnote)
                    .foregroundColor(theme.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if channelIsSubscribed {
                Button {
                    updateChannelSubscription(false)
                } label: {
                    Label("Отписаться от канала", systemImage: "bell.slash")
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(OutlinedActionButtonStyle())
                .disabled(isUpdatingChannel)

                Toggle("Уведомления", isOn: channelNotificationsBinding)
                    .tint(theme.accent)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(theme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .disabled(isUpdatingChannel)
            } else {
                Button {
                    updateChannelSubscription(true)
                } label: {
                    Label("Подписаться на канал", systemImage: "bell.badge")
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(FilledActionButtonStyle())
                .disabled(isUpdatingChannel)
            }

            if isUpdatingChannel {
                ProgressView()
                    .tint(theme.accent)
            }
        }
    }

    private var memberList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Участники")
                .font(.headline)
                .foregroundColor(theme.text)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 8)

            memberListContent
        }
        .padding(.bottom, 8)
        .background(theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(theme.borderSubtle, lineWidth: 1)
        )
    }

    @ViewBuilder
    private var memberListContent: some View {
        if let error = memberLoadError {
            Text(error)
                .font(.footnote)
                .foregroundColor(theme.textMuted)
                .padding(16)
        } else if isLoadingMembers {
            ProgressView("Загружаем участников…")
                .frame(maxWidth: .infinity, minHeight: 56)
        } else if members.isEmpty {
            Text("Участников пока нет")
                .font(.subheadline)
                .foregroundColor(theme.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
        } else {
            ForEach(members) { member in
                memberRow(member)
            }
        }
    }

    private func memberRow(_ member: RemoteChatMember) -> some View {
        HStack(spacing: 12) {
            AvatarView(symbol: "person.fill", name: member.displayName, size: 42)

            VStack(alignment: .leading, spacing: 2) {
                Text(member.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(theme.text)

                Text("@\(member.username)")
                    .font(.caption)
                    .foregroundColor(theme.textMuted)
            }

            Spacer(minLength: 8)

            Text(member.role)
                .font(.caption.weight(.medium))
                .foregroundColor(theme.accent)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 58)
    }

    private func loadMembers() async {
        guard showsMemberList else { return }

        isLoadingMembers = true
        memberLoadError = nil
        defer { isLoadingMembers = false }

        do {
            members = try await sessionManager.members(for: chat)
        } catch is CancellationError {
        } catch {
            memberLoadError = sessionManager.userMessage(for: error)
        }
    }

    private func infoRow(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(theme.textFaint)

            Text(value)
                .font(.body)
                .foregroundColor(theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(theme.divider)
                .frame(height: 1)
        }
    }

    private func updateChannelSubscription(_ subscribed: Bool) {
        guard !isUpdatingChannel else { return }

        isUpdatingChannel = true
        channelActionError = nil

        Task {
            defer { isUpdatingChannel = false }

            do {
                try await sessionManager.setChannelSubscription(subscribed, for: chat.id)
                channelIsSubscribed = subscribed
                dismiss()
            } catch {
                channelActionError = sessionManager.userMessage(for: error)
            }
        }
    }

    private func updateChannelNotifications(_ enabled: Bool) {
        guard !isUpdatingChannel else { return }

        isUpdatingChannel = true
        channelActionError = nil

        Task {
            defer { isUpdatingChannel = false }

            do {
                try await sessionManager.setChannelNotifications(enabled, for: chat.id)
                channelNotificationsEnabled = enabled
            } catch {
                channelActionError = sessionManager.userMessage(for: error)
            }
        }
    }

    private static func platformName(_ value: String) -> String {
        switch value.lowercased() {
        case "iphone", "ios": return "iPhone"
        case "ipad", "ipados": return "iPad"
        case "mac", "macos": return "Mac"
        case "web": return "Web"
        case "android": return "Android"
        default: return value
        }
    }
}

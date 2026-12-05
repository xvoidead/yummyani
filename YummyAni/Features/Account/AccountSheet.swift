import Foundation
import SwiftUI

struct AccountSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var library: LibraryStore

    @State private var login = ""
    @State private var password = ""
    @State private var showLogoutConfirmation = false
    @State private var showProfileEditor = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case login
        case password
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if account.profile != nil {
                        profileContent
                    } else if account.hasSession && account.isRestoring {
                        restoringContent
                    } else {
                        loginContent
                    }
                }
                .padding(.horizontal, Theme.contentPadding)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("АККАУНТ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(Theme.surfaceRaised)
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Закрыть")
                }
            }
        }
        .presentationDragIndicator(.visible)
        .confirmationDialog(
            "Выйти из аккаунта?",
            isPresented: $showLogoutConfirmation,
            titleVisibility: .visible
        ) {
            Button("Выйти", role: .destructive) {
                Task { await account.logout() }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Локальные избранное и история останутся на устройстве.")
        }
        .sheet(isPresented: $showProfileEditor) {
            if let profile = account.profile {
                ProfileEditSheet(profile: profile)
            }
        }
    }

    // MARK: - Login

    private var loginContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            SiteSectionBar(title: "Вход в аккаунт")

            VStack(alignment: .leading, spacing: 6) {
                Text("СИНХРОНИЗАЦИЯ")
                    .font(.app(10, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(Theme.brand)

                Text("Войдите, чтобы избранное сохранялось в вашем профиле yummyani.me и было доступно с других устройств.")
                    .font(.app(12, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .lineSpacing(3)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))

            if let message = account.profileError, account.hasSession {
                InlineErrorView(message: message) {
                    Task { await account.refreshProfile() }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                inputField(
                    title: "ЛОГИН ИЛИ E-MAIL",
                    icon: "person",
                    field: .login
                ) {
                    TextField("", text: $login)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focusedField, equals: .login)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .password }
                }

                inputField(
                    title: "ПАРОЛЬ",
                    icon: "lock",
                    field: .password
                ) {
                    SecureField("", text: $password)
                        .textContentType(.password)
                        .focused($focusedField, equals: .password)
                        .submitLabel(.go)
                        .onSubmit(submit)
                }
            }

            if let message = account.loginError {
                InlineErrorView(message: message)
            }

            Button(action: submit) {
                HStack(spacing: 8) {
                    if account.isLoggingIn {
                        ProgressView()
                            .tint(Theme.onAccent)
                    } else {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 12, weight: .bold))
                    }
                    Text(account.isLoggingIn ? "ВХОДИМ…" : "ВОЙТИ")
                        .font(.app(13, weight: .bold))
                        .tracking(0.8)
                }
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Theme.accentGradient)
                )
                .accentGlow(radius: 14, intensity: 0.3)
            }
            .buttonStyle(.plain)
            .disabled(account.isLoggingIn || login.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || password.isEmpty)
            .opacity(login.isEmpty || password.isEmpty ? 0.6 : 1)

            HStack(spacing: 10) {
                Link(destination: AppConfiguration.siteBaseURL.appendingPathComponent("register")) {
                    Text("РЕГИСТРАЦИЯ")
                        .font(.app(11, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Theme.accent)
                        )
                        .accentGlow(radius: 10, intensity: 0.18)
                }

                Link(destination: AppConfiguration.siteBaseURL.appendingPathComponent("login/reset-password")) {
                    Text("ЗАБЫЛИ ПАРОЛЬ?")
                        .font(.app(10, weight: .bold))
                        .tracking(0.4)
                        .foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(Theme.stroke, lineWidth: 1)
                        )
                }
            }

            if account.hasSession {
                Button {
                    showLogoutConfirmation = true
                } label: {
                    Text("ВЫЙТИ ИЗ АККАУНТА")
                        .font(.app(10, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
            }

            Text("Пароль передаётся напрямую на api.yani.tv. Приложение не хранит его — только полученный токен в защищённом хранилище iOS.")
                .font(.app(10, weight: .regular))
                .foregroundStyle(Theme.textTertiary)
                .lineSpacing(2)
                .padding(.top, 2)
        }
    }

    @ViewBuilder
    private func inputField<Content: View>(
        title: String,
        icon: String,
        field: Field,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.app(9, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Theme.textTertiary)

            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(focusedField == field ? Theme.brand : Theme.textTertiary)
                    .frame(width: 18)

                content()
                    .font(.app(14, weight: .regular))
                    .foregroundStyle(Theme.textPrimary)
            }
            .padding(.horizontal, 11)
            .frame(height: 44)
            .background(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(focusedField == field ? Theme.brand : Theme.stroke, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
    }

    // MARK: - Profile

    private var profileContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let profile = account.profile {
                profileHeader(profile)
                statsRow
                editProfileButton
            }

            SiteSectionBar(title: "Синхронизация")

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 9) {
                    Image(systemName: syncIcon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(syncTint)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(syncTitle)
                            .font(.app(11, weight: .bold))
                            .tracking(0.4)
                            .foregroundStyle(Theme.textPrimary)

                        Text(syncMessage)
                            .font(.app(10, weight: .regular))
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)
                }

                HStack(spacing: 8) {
                    Button {
                        Task {
                            await account.refreshProfile()
                            await account.synchronizeFavorites(with: library)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 11, weight: .bold))
                            Text("ОБНОВИТЬ")
                                .font(.app(10, weight: .bold))
                                .tracking(0.5)
                        }
                        .foregroundStyle(Theme.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Theme.surfaceRaised)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(Theme.stroke, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        showLogoutConfirmation = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 11, weight: .bold))
                            Text("ВЫЙТИ")
                                .font(.app(10, weight: .bold))
                                .tracking(0.5)
                        }
                        .foregroundStyle(Theme.brand)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Theme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(Theme.brand.opacity(0.55), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))

            if let profile = account.profile {
                profileDetails(profile)
            }

            Link(destination: AppConfiguration.siteBaseURL.appendingPathComponent("users/\(account.profile?.id ?? 0)")) {
                HStack {
                    Text("ОТКРЫТЬ ПРОФИЛЬ НА САЙТЕ")
                        .font(.app(10, weight: .bold))
                        .tracking(0.5)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(Theme.textSecondary)
                .padding(12)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
        }
    }

    private var editProfileButton: some View {
        Button {
            showProfileEditor = true
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "pencil")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 26, height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.accent)
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text("РЕДАКТИРОВАТЬ ПРОФИЛЬ")
                        .font(.app(11, weight: .bold))
                        .tracking(0.4)
                        .foregroundStyle(Theme.textPrimary)

                    Text("Никнейм, фото, «О себе», приватность и уведомления")
                        .font(.app(9, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .stroke(Theme.brand.opacity(0.45), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var syncIcon: String {
        if account.syncError != nil {
            return "exclamationmark.triangle.fill"
        }
        return library.favoritesDirty ? "arrow.triangle.2.circlepath" : "checkmark.seal.fill"
    }

    private var syncTint: Color {
        if account.syncError != nil {
            return Theme.gold
        }
        return library.favoritesDirty ? Theme.brand : Theme.success
    }

    private var syncTitle: String {
        if account.syncError != nil {
            return "НЕ УДАЛОСЬ СИНХРОНИЗИРОВАТЬ"
        }
        if library.favoritesDirty {
            let count = library.pendingSyncCount
            return "ЖДЁТ СИНХРОНИЗАЦИИ · \(count)"
        }
        return "СПИСКИ СИНХРОНИЗИРОВАНЫ"
    }

    private var syncMessage: String {
        if let error = account.syncError {
            return error
        }
        if library.favoritesDirty {
            return "Есть локальные изменения. Нажмите «Обновить», чтобы отправить их в профиль на сайте."
        }
        return "Ваши списки и любимое совпадают с профилем на сайте."
    }

    private func profileHeader(_ profile: UserProfile) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Group {
                if let avatar = account.avatarDisplayURL {
                    RemoteImage(url: avatar)
                } else {
                    ZStack {
                        Theme.surfaceRaised
                        Text(profile.initials)
                            .font(.app(22, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
            }
            .frame(width: 74, height: 74)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Theme.brand, lineWidth: 2)
            )

            VStack(alignment: .leading, spacing: 5) {
                Text(profile.nickname)
                    .font(.app(21, weight: .heavy))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    if let role = profile.roleText {
                        Text(role.uppercased())
                            .font(.app(8, weight: .bold))
                            .tracking(0.5)
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 2, style: .continuous)
                                    .fill(Theme.brand)
                            )
                    }

                    Text("ID \(profile.id)")
                        .font(.app(9, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                }

                if let registered = profile.registeredText {
                    Text("НА САЙТЕ С \(registered.uppercased())")
                        .font(.app(8, weight: .semibold))
                        .tracking(0.4)
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.backgroundElevated)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.brand)
                .frame(height: 2)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
    }

    private var statsRow: some View {
        HStack(spacing: 0) {
            statItem(value: "\(library.items.count)", title: "В СПИСКАХ")
            Rectangle()
                .fill(Theme.stroke)
                .frame(width: 1, height: 34)
            statItem(value: "\(library.favorites.count)", title: "ЛЮБИМОЕ")
            Rectangle()
                .fill(Theme.stroke)
                .frame(width: 1, height: 34)
            statItem(value: "\(library.history.count)", title: "ИСТОРИЯ")
            Rectangle()
                .fill(Theme.stroke)
                .frame(width: 1, height: 34)
            statItem(value: account.hasSession ? "ON" : "OFF", title: "СЕССИЯ", accent: account.hasSession)
        }
        .padding(.vertical, 10)
        .background(Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
    }

    private func statItem(value: String, title: String, accent: Bool = false) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.app(17, weight: .bold))
                .foregroundStyle(accent ? Theme.success : Theme.textPrimary)
            Text(title)
                .font(.app(8, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private func profileDetails(_ profile: UserProfile) -> some View {
        VStack(spacing: 0) {
            if let about = profile.about?.trimmingCharacters(in: .whitespacesAndNewlines), !about.isEmpty {
                detailRow(title: "О себе", value: about)
                Rectangle().fill(Theme.stroke).frame(height: 1)
            }

            if let sex = profile.sexText {
                detailRow(title: "Пол", value: sex)
                Rectangle().fill(Theme.stroke).frame(height: 1)
            }

            if let birthDate = profile.birthDateText {
                detailRow(title: "Дата рождения", value: birthDate)
                Rectangle().fill(Theme.stroke).frame(height: 1)
            }

            if let registered = profile.registeredText {
                detailRow(title: "Регистрация", value: registered)
                Rectangle().fill(Theme.stroke).frame(height: 1)
            }

            detailRow(title: "Приватность списков", value: profile.listsPrivacyText)
        }
        .padding(.horizontal, 12)
        .background(Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
    }

    private func detailRow(title: String, value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title)
                .font(.app(11, weight: .regular))
                .foregroundStyle(Theme.textTertiary)
            Spacer(minLength: 10)
            Text(value)
                .font(.app(11, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 10)
    }

    // MARK: - Restore

    private var restoringContent: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(Theme.accent)
            Text("ВОССТАНАВЛИВАЕМ СЕССИЮ")
                .font(.app(11, weight: .bold))
                .tracking(0.7)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    // MARK: - Actions

    private func submit() {
        guard !account.isLoggingIn else { return }
        focusedField = nil
        Task {
            let success = await account.login(login: login, password: password)
            if success {
                password = ""
                login = ""
            }
        }
    }
}

import Foundation
import PhotosUI
import SwiftUI
import UIKit

/// Полное редактирование профиля yummyani.me: никнейм, «О себе», пол,
/// дата рождения, приватность списков, скрытие ссылок и уведомления.
/// Аватар загружается отдельным запросом сырыми байтами PNG 350×350.
struct ProfileEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var account: AccountStore

    private let original: UserProfile

    @State private var nickname: String
    @State private var about: String
    @State private var sex: Int
    @State private var usesBirthDate: Bool
    @State private var birthDate: Date
    @State private var listsPrivacy: String
    @State private var hideVK: Bool
    @State private var hideTelegram: Bool
    @State private var hideShikimori: Bool
    @State private var notifyVK: Bool
    @State private var notifyTelegram: Bool

    @State private var avatarItem: PhotosPickerItem?
    @State private var isPreparingAvatar = false
    @State private var localError: String?
    @State private var showRemoveAvatarConfirmation = false
    @State private var didAttemptSave = false

    init(profile: UserProfile) {
        original = profile
        _nickname = State(initialValue: profile.nickname)
        _about = State(initialValue: profile.about ?? "")
        _sex = State(initialValue: profile.sex ?? 0)
        let privacy = profile.listsPrivacy ?? ""
        let supportedPrivacy = ["public", "friends", "authed", "none"]
        _listsPrivacy = State(
            initialValue: supportedPrivacy.contains(privacy) ? privacy : "public"
        )
        _hideVK = State(initialValue: profile.hidesVK)
        _hideTelegram = State(initialValue: profile.hidesTelegram)
        _hideShikimori = State(initialValue: profile.hidesShikimori)
        _notifyVK = State(initialValue: profile.notifiesVK)
        _notifyTelegram = State(initialValue: profile.notifiesTelegram)

        if let date = profile.birthDate {
            _usesBirthDate = State(initialValue: true)
            _birthDate = State(initialValue: date)
        } else {
            _usesBirthDate = State(initialValue: false)
            let fallback = Calendar.current.date(
                from: DateComponents(year: 2000, month: 1, day: 1)
            ) ?? Date()
            _birthDate = State(initialValue: fallback)
        }
    }

    private var currentProfile: UserProfile {
        account.profile ?? original
    }

    private var avatarURL: URL? {
        account.avatarDisplayURL
    }

    private var hasAvatar: Bool {
        avatarURL != nil
    }

    private var trimmedNickname: String {
        nickname.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isNicknameValid: Bool {
        let pattern = "^[A-Za-z0-9_. ]{3,16}$"
        return trimmedNickname.range(of: pattern, options: .regularExpression) != nil
    }

    /// Показываем подсказку только после попытки сохранить или когда поле
    /// уже заполнено, чтобы не пугать пользователя пустой формой.
    private var nicknameHint: String? {
        guard didAttemptSave || !nickname.isEmpty else { return nil }
        if trimmedNickname.isEmpty {
            return "Введите никнейм."
        }
        if !isNicknameValid {
            return "3–16 символов: латиница, цифры, точка, пробел и _."
        }
        return nil
    }

    private var errorMessage: String? {
        localError ?? account.avatarError ?? account.profileSaveError
    }

    private var birthDateRange: ClosedRange<Date> {
        let calendar = Calendar.current
        let start = calendar.date(
            from: DateComponents(year: 1900, month: 1, day: 1)
        ) ?? Date.distantPast
        return start...Date()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    avatarSection

                    if let message = errorMessage {
                        InlineErrorView(message: message)
                    }

                    identitySection
                    aboutSection
                    privacySection
                    notificationSection

                    Text("Изменения применяются к профилю на yummyani.me сразу после сохранения. Никнейм на сайте можно менять не чаще одного раза в месяц.")
                        .font(.app(10, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineSpacing(3)
                }
                .padding(.horizontal, Theme.contentPadding)
                .padding(.top, 10)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("ПРОФИЛЬ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Отмена") {
                        dismiss()
                    }
                    .font(.app(12, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .disabled(account.isSavingProfile || isPreparingAvatar || account.isUpdatingAvatar)
                }

                ToolbarItem(placement: .topBarTrailing) {
                    saveButton
                }
            }
        }
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(account.isSavingProfile || isPreparingAvatar || account.isUpdatingAvatar)
        .onAppear {
            account.clearProfileEditErrors()
        }
        .onChange(of: avatarItem) { _, item in
            guard let item else { return }
            Task {
                await loadAvatar(item)
            }
        }
        .confirmationDialog(
            "Удалить аватар?",
            isPresented: $showRemoveAvatarConfirmation,
            titleVisibility: .visible
        ) {
            Button("Удалить", role: .destructive) {
                Task {
                    await account.removeAvatar()
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Вместо фото будет показываться первая буква никнейма.")
        }
    }

    private var saveButton: some View {
        Button {
            didAttemptSave = true
            guard isNicknameValid else { return }
            save()
        } label: {
            if account.isSavingProfile {
                ProgressView()
                    .tint(Theme.brand)
            } else {
                Text("СОХРАНИТЬ")
                    .font(.app(11, weight: .bold))
                    .tracking(0.5)
            }
        }
        .foregroundStyle(Theme.brand)
        .disabled(!isNicknameValid || account.isSavingProfile || isPreparingAvatar || account.isUpdatingAvatar)
    }

    // MARK: - Avatar

    private var avatarSection: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                if let avatarURL {
                    RemoteImage(url: avatarURL)
                } else {
                    Theme.surfaceRaised
                    Text(currentProfile.initials)
                        .font(.app(28, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                }

                if isPreparingAvatar || account.isUpdatingAvatar {
                    Color.black.opacity(0.62)
                    ProgressView()
                        .tint(Theme.accent)
                }
            }
            .frame(width: 88, height: 88)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Theme.brand, lineWidth: 2)
            )

            VStack(alignment: .leading, spacing: 7) {
                PhotosPicker(selection: $avatarItem, matching: .images) {
                    HStack(spacing: 6) {
                        Image(systemName: "photo")
                            .font(.system(size: 10, weight: .bold))
                        Text("СМЕНИТЬ ФОТО")
                            .font(.app(10, weight: .bold))
                            .tracking(0.5)
                    }
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 11)
                    .frame(height: 34)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Theme.accent)
                    )
                }
                .disabled(account.isUpdatingAvatar || isPreparingAvatar)

                if hasAvatar {
                    Button {
                        showRemoveAvatarConfirmation = true
                    } label: {
                        Text("УДАЛИТЬ ФОТО")
                            .font(.app(9, weight: .bold))
                            .tracking(0.4)
                            .foregroundStyle(Theme.brand)
                    }
                    .buttonStyle(.plain)
                    .disabled(account.isUpdatingAvatar || isPreparingAvatar)
                }

                Text("Квадратное фото обрежется до 350×350.")
                    .font(.app(9, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
    }

    // MARK: - Identity

    private var identitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SiteSectionBar(title: "Основное")

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("Никнейм")

                    TextField("", text: $nickname)
                        .font(.app(14, weight: .regular))
                        .foregroundStyle(Theme.textPrimary)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 11)
                        .frame(height: 42)
                        .background(Theme.surfaceRaised)
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(
                                    nicknameHint == nil ? Theme.stroke : Theme.brand.opacity(0.7),
                                    lineWidth: 1
                                )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))

                    if let nicknameHint {
                        Text(nicknameHint)
                            .font(.app(9, weight: .regular))
                            .foregroundStyle(Theme.brand)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("Пол")

                    Picker("Пол", selection: $sex) {
                        Text("Не указан").tag(0)
                        Text("Мужской").tag(1)
                        Text("Женский").tag(2)
                    }
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("Дата рождения")

                    Toggle(isOn: $usesBirthDate) {
                        Text("Указать дату рождения")
                            .font(.app(12, weight: .medium))
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .tint(Theme.brand)

                    if usesBirthDate {
                        DatePicker(
                            "Дата",
                            selection: $birthDate,
                            in: birthDateRange,
                            displayedComponents: .date
                        )
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .tint(Theme.brand)
                    }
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
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("О СЕБЕ")
                    .font(.app(11, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(Theme.textPrimary)

                Spacer()

                Text("\(about.count)/1000")
                    .font(.app(9, weight: .semibold))
                    .foregroundStyle(about.count > 1000 ? Theme.brand : Theme.textTertiary)
            }

            ZStack(alignment: .topLeading) {
                if about.isEmpty {
                    Text("Расскажите о себе…")
                        .font(.app(13, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .padding(.top, 12)
                        .padding(.leading, 10)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $about)
                    .font(.app(13, weight: .regular))
                    .foregroundColor(Theme.textPrimary)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 118)
                    .padding(4)
                    .onChange(of: about) { _, value in
                        if value.count > 1000 {
                            about = String(value.prefix(1000))
                        }
                    }
            }
            .background(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(
                        about.count > 1000 ? Theme.brand.opacity(0.7) : Theme.stroke,
                        lineWidth: 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
    }

    // MARK: - Privacy

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SiteSectionBar(title: "Приватность")

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    fieldLabel("Кто видит мои списки")

                    Picker("Приватность списков", selection: $listsPrivacy) {
                        Text("Все").tag("public")
                        Text("Друзья").tag("friends")
                        Text("Авторизованные").tag("authed")
                        Text("Никто").tag("none")
                    }
                    .pickerStyle(.menu)
                    .tint(Theme.brand)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Rectangle()
                    .fill(Theme.stroke)
                    .frame(height: 1)

                Toggle(isOn: $hideVK) {
                    toggleLabel("Скрыть ВКонтакте", subtitle: "Ссылка не видна другим пользователям")
                }
                .tint(Theme.brand)

                Toggle(isOn: $hideTelegram) {
                    toggleLabel("Скрыть Telegram", subtitle: "Ссылка не видна другим пользователям")
                }
                .tint(Theme.brand)

                Toggle(isOn: $hideShikimori) {
                    toggleLabel("Скрыть Shikimori", subtitle: "Ссылка не видна другим пользователям")
                }
                .tint(Theme.brand)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        }
    }

    // MARK: - Notifications

    private var notificationSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SiteSectionBar(title: "Уведомления")

            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: $notifyVK) {
                    toggleLabel("ВКонтакте", subtitle: "Сообщения о событиях в профиле")
                }
                .tint(Theme.brand)

                Toggle(isOn: $notifyTelegram) {
                    toggleLabel("Telegram", subtitle: "Сообщения через бота yummy_animeBot")
                }
                .tint(Theme.brand)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        }
    }

    // MARK: - Helpers

    private func fieldLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.app(9, weight: .bold))
            .tracking(0.8)
            .foregroundStyle(Theme.textTertiary)
    }

    private func toggleLabel(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.app(12, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)

            Text(subtitle)
                .font(.app(9, weight: .regular))
                .foregroundStyle(Theme.textTertiary)
        }
    }

    private func save() {
        localError = nil
        let draft = ProfileEditDraft(
            nickname: trimmedNickname,
            about: about.trimmingCharacters(in: .whitespacesAndNewlines),
            sex: sex,
            birthDate: usesBirthDate ? birthDate : nil,
            listsPrivacy: listsPrivacy,
            hideVK: hideVK,
            hideTelegram: hideTelegram,
            hideShikimori: hideShikimori,
            notifyVK: notifyVK,
            notifyTelegram: notifyTelegram
        )

        Task {
            if await account.saveProfile(draft) {
                dismiss()
            }
        }
    }

    private func loadAvatar(_ item: PhotosPickerItem) async {
        guard !isPreparingAvatar else { return }
        isPreparingAvatar = true
        localError = nil
        defer { isPreparingAvatar = false }

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data),
                  let prepared = Self.preparedAvatarData(from: image) else {
                localError = "Не удалось прочитать изображение. Выберите другое фото."
                avatarItem = nil
                return
            }

            guard !Task.isCancelled else { return }
            if await account.uploadAvatar(prepared) {
                avatarItem = nil
            }
        } catch {
            localError = "Не удалось загрузить фото: \(error.localizedDescription)"
            avatarItem = nil
        }
    }

    /// Обрезает изображение по центру и сжимает до 350×350 PNG — так же,
    /// как это делает сайт перед отправкой на сервер.
    private static func preparedAvatarData(from image: UIImage) -> Data? {
        let target = CGSize(width: 350, height: 350)
        guard image.size.width > 0, image.size.height > 0 else { return nil }

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: target, format: format)

        let result = renderer.image { _ in
            let scale = max(target.width / image.size.width, target.height / image.size.height)
            let drawSize = CGSize(
                width: image.size.width * scale,
                height: image.size.height * scale
            )
            let origin = CGPoint(
                x: (target.width - drawSize.width) / 2,
                y: (target.height - drawSize.height) / 2
            )
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }

        return result.pngData()
    }
}

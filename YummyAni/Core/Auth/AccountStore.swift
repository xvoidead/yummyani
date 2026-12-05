import Foundation
import Combine

@MainActor
final class AccountStore: ObservableObject {
    @Published private(set) var profile: UserProfile?
    @Published private(set) var hasSession: Bool
    @Published private(set) var isRestoring = false
    @Published private(set) var isLoggingIn = false
    @Published private(set) var isLoggingOut = false
    @Published private(set) var profileError: String?
    @Published private(set) var loginError: String?
    @Published private(set) var syncError: String?
    @Published private(set) var isSavingProfile = false
    @Published private(set) var isUpdatingAvatar = false
    @Published private(set) var profileSaveError: String?
    @Published private(set) var avatarError: String?
    /// Увеличивается после смены аватара, чтобы SwiftUI перезагрузил картинку
    /// даже если сервер вернул тот же адрес файла.
    @Published private(set) var avatarVersion = 0

    private let api = APIClient.shared
    private var didRestore = false

    init() {
        hasSession = AuthTokenStore.token != nil
    }

    var displayName: String {
        profile?.nickname ?? "YummyAnime"
    }

    /// Аватар с версионным параметром: после загрузки нового фото адрес
    /// остаётся прежним, но кэш изображений получает новый ключ.
    var avatarDisplayURL: URL? {
        guard let url = profile?.avatarURL else { return nil }
        guard avatarVersion > 0,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        var items = components.queryItems ?? []
        items.removeAll(where: { $0.name == "v" })
        items.append(URLQueryItem(name: "v", value: String(avatarVersion)))
        components.queryItems = items
        return components.url ?? url
    }

    /// Восстанавливаем сессию один раз при запуске приложения.
    func restoreSession() async {
        guard !didRestore else { return }
        didRestore = true

        guard hasSession else { return }

        isRestoring = true
        defer { isRestoring = false }

        if AuthTokenStore.needsRefresh,
           let refreshed = try? await api.refreshToken() {
            AuthTokenStore.save(refreshed)
        }

        await loadProfile(clearSessionOnUnauthorized: true)
    }

    @discardableResult
    func login(login: String, password: String) async -> Bool {
        let trimmedLogin = login.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedLogin.isEmpty, !password.isEmpty else {
            loginError = "Введите логин и пароль."
            return false
        }

        isLoggingIn = true
        loginError = nil
        defer { isLoggingIn = false }

        do {
            let token = try await api.login(login: trimmedLogin, password: password)

            guard AuthTokenStore.save(token) else {
                loginError = "Не удалось сохранить сессию на устройстве."
                return false
            }

            hasSession = true
            await loadProfile(clearSessionOnUnauthorized: false)
            return profile != nil
        } catch {
            loginError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return false
        }
    }

    func logout() async {
        guard isLoggingOut == false else { return }
        isLoggingOut = true
        defer { isLoggingOut = false }

        try? await api.logout()
        AuthTokenStore.clear()
        hasSession = false
        profile = nil
        profileError = nil
        syncError = nil
        profileSaveError = nil
        avatarError = nil
        avatarVersion = 0
    }

    func refreshProfile() async {
        guard hasSession else { return }
        isRestoring = true
        defer { isRestoring = false }
        await loadProfile(clearSessionOnUnauthorized: true)
    }

    /// Сохраняет профиль: сначала настройки, затем никнейм, после чего
    /// перечитывает профиль, чтобы экран показывал данные сервера.
    @discardableResult
    func saveProfile(_ draft: ProfileEditDraft) async -> Bool {
        guard let userID = profile?.id else {
            profileSaveError = "Профиль ещё не загружен. Попробуйте обновить экран."
            return false
        }

        let nickname = draft.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !nickname.isEmpty else {
            profileSaveError = "Никнейм не может быть пустым."
            return false
        }

        isSavingProfile = true
        profileSaveError = nil
        defer { isSavingProfile = false }

        do {
            try await api.updateProfileSettings(draft.settingsPayload)
            if nickname != profile?.nickname {
                try await api.updateNickname(userID: userID, nickname: nickname)
            }
            profile = try await api.profile()
            profileError = nil
            return true
        } catch {
            profileSaveError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return false
        }
    }

    @discardableResult
    func uploadAvatar(_ data: Data) async -> Bool {
        guard let userID = profile?.id else { return false }
        guard !data.isEmpty else {
            avatarError = "Не удалось подготовить изображение."
            return false
        }

        isUpdatingAvatar = true
        avatarError = nil
        defer { isUpdatingAvatar = false }

        do {
            try await api.uploadAvatar(userID: userID, data: data)
            URLCache.shared.removeAllCachedResponses()
            profile = try await api.profile()
            avatarVersion += 1
            return true
        } catch {
            avatarError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return false
        }
    }

    @discardableResult
    func removeAvatar() async -> Bool {
        guard let userID = profile?.id else { return false }

        isUpdatingAvatar = true
        avatarError = nil
        defer { isUpdatingAvatar = false }

        do {
            try await api.deleteAvatar(userID: userID)
            URLCache.shared.removeAllCachedResponses()
            profile = try await api.profile()
            avatarVersion += 1
            return true
        } catch {
            avatarError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return false
        }
    }

    func clearProfileEditErrors() {
        profileSaveError = nil
        avatarError = nil
    }

    func fetchAccountFavorites() async -> [StoredAnime]? {
        guard let userID = profile?.id else { return nil }

        do {
            let entries = try await api.accountFavorites(userID: userID)
            syncError = nil
            return entries.map(\.storedAnime)
        } catch {
            syncError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return nil
        }
    }

    /// Отправляет изменение избранного на сервер.
    /// Возвращает `true`, если сервер подтвердил запрос или сессии нет.
    @discardableResult
    func setFavorite(animeID: Int, isFavorite: Bool) async -> Bool {
        guard hasSession else { return true }

        do {
            try await api.setFavorite(animeID: animeID, isFavorite: isFavorite)
            syncError = nil
            return true
        } catch {
            syncError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return false
        }
    }

    /// Забирает избранное с сервера, применяет накопленные изменения и,
    /// при первом обмене, загружает локальные избранные тайтлы.
    func synchronizeFavorites(
        local: [StoredAnime],
        pendingChanges: [Int: Bool],
        mergeLocal: Bool
    ) async -> [StoredAnime]? {
        guard hasSession, let userID = profile?.id else { return nil }

        do {
            let remote = try await api.accountFavorites(userID: userID)

            var byID: [Int: StoredAnime] = [:]
            var order: [Int] = []
            for entry in remote {
                let item = entry.storedAnime
                if byID[item.id] == nil {
                    order.append(item.id)
                }
                byID[item.id] = item
            }

            if mergeLocal {
                for item in local where byID[item.id] == nil {
                    if pendingChanges[item.id] == false { continue }
                    try await api.setFavorite(animeID: item.id, isFavorite: true)
                    byID[item.id] = item
                    order.append(item.id)
                }
            }

            for (animeID, shouldBeFavorite) in pendingChanges {
                if shouldBeFavorite {
                    try await api.setFavorite(animeID: animeID, isFavorite: true)
                    if byID[animeID] == nil,
                       let item = local.first(where: { $0.id == animeID }) {
                        byID[animeID] = item
                        order.append(animeID)
                    }
                } else if !mergeLocal {
                    // При самом первом обмене не удаляем серверное избранное:
                    // локальная очистка могла быть просто сбросом приложения.
                    try await api.setFavorite(animeID: animeID, isFavorite: false)
                    byID[animeID] = nil
                }
            }

            syncError = nil
            return order.compactMap { byID[$0] }
        } catch {
            syncError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return nil
        }
    }

    /// Удаляет избранное на сервере (используется при полной очистке).
    @discardableResult
    func removeFavorites(ids: [Int]) async -> Bool {
        guard hasSession else { return true }

        do {
            for id in ids {
                try await api.setFavorite(animeID: id, isFavorite: false)
            }
            syncError = nil
            return true
        } catch {
            syncError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return false
        }
    }

    func clearLoginError() {
        loginError = nil
    }

    func clearSyncError() {
        syncError = nil
    }

    private func loadProfile(clearSessionOnUnauthorized: Bool) async {
        do {
            profile = try await api.profile()
            profileError = nil
        } catch {
            let message = (error as? APIError)?.errorDescription ?? error.localizedDescription
            profileError = message

            if clearSessionOnUnauthorized, case APIError.unauthorized = error {
                AuthTokenStore.clear()
                hasSession = false
                profile = nil
                profileError = nil
            }
        }
    }
}

@MainActor
extension AccountStore {
    /// Сливает серверное и локальное избранное, обновляя `LibraryStore`.
    func synchronizeFavorites(with library: LibraryStore) async {
        guard hasSession, profile != nil else { return }

        let mergeLocal = !library.hasSyncedFavorites
        guard let merged = await synchronizeFavorites(
            local: library.favorites,
            pendingChanges: library.pendingFavoriteChanges,
            mergeLocal: mergeLocal
        ) else { return }

        library.replaceFavorites(merged)
        library.markFavoritesSynced()
    }

    /// Отправляет одно изменение и снимает отметку о несинхронизированной правке.
    func saveFavoriteChange(animeID: Int, isFavorite: Bool, library: LibraryStore) async {
        if await setFavorite(animeID: animeID, isFavorite: isFavorite) {
            library.markFavoriteSynced(id: animeID)
        }
    }
}

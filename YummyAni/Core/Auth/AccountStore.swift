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

    func fetchAccountLists() async -> [StoredAnime]? {
        guard let userID = profile?.id else { return nil }

        do {
            let entries = try await api.accountLists(userID: userID)
            syncError = nil
            return entries.map(\.storedAnime)
        } catch {
            syncError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return nil
        }
    }

    /// Отправляет изменение «Любимого» на сервер.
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

    /// Отправляет изменение статусного списка («Смотрю», «В планах» и т.д.) на сервер.
    @discardableResult
    func setList(animeID: Int, list: AnimeListKind?) async -> Bool {
        guard hasSession else { return true }

        do {
            try await api.setList(animeID: animeID, list: list)
            syncError = nil
            return true
        } catch {
            syncError = (error as? APIError)?.errorDescription ?? error.localizedDescription
            return false
        }
    }

    /// Забирает списки с сервера, применяет накопленные изменения и,
    /// при первом обмене, загружает локальные списки.
    func synchronizeLibrary(
        local: [StoredAnime],
        pendingFavoriteChanges: [Int: Bool],
        pendingListChanges: [Int: PendingListAction],
        mergeLocal: Bool
    ) async -> [StoredAnime]? {
        guard hasSession, let userID = profile?.id else { return nil }

        do {
            let remote = try await api.accountLists(userID: userID)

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
                for item in local {
                    if item.isFavorite,
                       pendingFavoriteChanges[item.id] != false,
                       byID[item.id]?.isFavorite != true {
                        try await api.setFavorite(animeID: item.id, isFavorite: true)
                        if var existing = byID[item.id] {
                            existing.isFavorite = true
                            byID[item.id] = existing
                        } else {
                            byID[item.id] = item
                            order.append(item.id)
                        }
                    }

                    if let localList = item.list,
                       pendingListChanges[item.id] == nil,
                       byID[item.id]?.list == nil {
                        try await api.setList(animeID: item.id, list: localList)
                        if var existing = byID[item.id] {
                            existing.list = localList
                            byID[item.id] = existing
                        } else {
                            byID[item.id] = item
                            order.append(item.id)
                        }
                    }
                }
            }

            for (animeID, shouldBeFavorite) in pendingFavoriteChanges {
                if shouldBeFavorite {
                    try await api.setFavorite(animeID: animeID, isFavorite: true)
                    if var existing = byID[animeID] {
                        existing.isFavorite = true
                        byID[animeID] = existing
                    } else if var item = local.first(where: { $0.id == animeID }) {
                        item.isFavorite = true
                        byID[animeID] = item
                        order.append(animeID)
                    }
                } else if !mergeLocal {
                    // При самом первом обмене не удаляем серверное избранное:
                    // локальная очистка могла быть просто сбросом приложения.
                    try await api.setFavorite(animeID: animeID, isFavorite: false)
                    byID[animeID]?.isFavorite = false
                }
            }

            for (animeID, action) in pendingListChanges {
                switch action {
                case .set(let list):
                    try await api.setList(animeID: animeID, list: list)
                    if var existing = byID[animeID] {
                        existing.list = list
                        byID[animeID] = existing
                    } else if var item = local.first(where: { $0.id == animeID }) {
                        item.list = list
                        byID[animeID] = item
                        order.append(animeID)
                    }
                case .remove:
                    if !mergeLocal {
                        try await api.setList(animeID: animeID, list: nil)
                        byID[animeID]?.list = nil
                    }
                }
            }

            syncError = nil
            return order.compactMap { id in
                guard let item = byID[id], item.isFavorite || item.list != nil else {
                    return nil
                }
                return item
            }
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

    /// Удаляет тайтлы из статусных списков на сервере.
    @discardableResult
    func removeFromLists(ids: [Int]) async -> Bool {
        guard hasSession else { return true }

        do {
            for id in ids {
                try await api.setList(animeID: id, list: nil)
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
    /// Сливает серверные и локальные списки + историю просмотров, обновляя `LibraryStore`.
    func synchronizeLibrary(with library: LibraryStore) async {
        guard hasSession, profile != nil else { return }

        let mergeLocal = !library.hasSyncedFavorites
        if let merged = await synchronizeLibrary(
            local: library.items,
            pendingFavoriteChanges: library.pendingFavoriteChanges,
            pendingListChanges: library.pendingListChanges,
            mergeLocal: mergeLocal
        ) {
            library.replaceLibrary(merged)
            library.markLibrarySynced()
        }

        await synchronizeWatches(with: library)
    }

    func synchronizeWatches(with library: LibraryStore) async {
        guard hasSession, profile != nil else { return }

        for payload in library.pendingWatchUpdates.values {
            do {
                try await api.markVideoWatched(
                    videoID: payload.videoID,
                    time: payload.time,
                    duration: payload.duration,
                    date: payload.date
                )
                library.markWatchSynced(videoID: payload.videoID, atDate: payload.date)
            } catch {
                // Прогресс останется в очереди до следующей синхронизации.
            }
        }

        do {
            async let lastWatchesTask = api.lastWatches(localWatches: library.localWatchQueryStrings)
            async let historyTask: [RemoteWatchEntry]? = try? await api.watchHistory(limit: 100, offset: 0)
            let (lastWatches, fullHistory) = try await (lastWatchesTask, historyTask)
            let combined = (fullHistory ?? []) + lastWatches
            library.mergeRemoteWatches(combined)
        } catch {
            // Игнорируем ошибку подтягивания истории, чтобы не сбивать основной экран.
        }
    }

    func synchronizeFavorites(with library: LibraryStore) async {
        await synchronizeLibrary(with: library)
    }

    /// Отправляет прогресс просмотра серии на сервер, сохраняя в очередь при ошибке.
    func saveWatchProgress(videoID: Int, position: Double, duration: Double?, library: LibraryStore) async {
        guard hasSession,
              let payload = library.queueWatchSync(videoID: videoID, position: position, duration: duration) else {
            return
        }

        do {
            try await api.markVideoWatched(
                videoID: payload.videoID,
                time: payload.time,
                duration: payload.duration,
                date: payload.date
            )
            library.markWatchSynced(videoID: payload.videoID, atDate: payload.date)
        } catch {
            // Прогресс останется в pendingWatchUpdates и отправится позже.
        }
    }

    func deleteWatch(videoID: Int) async {
        guard hasSession else { return }
        try? await api.deleteVideoWatch(videoID: videoID)
    }

    /// Отправляет одно изменение «Любимого» и снимает отметку о несинхронизированной правке.
    func saveFavoriteChange(animeID: Int, isFavorite: Bool, library: LibraryStore) async {
        if await setFavorite(animeID: animeID, isFavorite: isFavorite) {
            library.markFavoriteSynced(id: animeID)
        }
    }

    /// Отправляет одно изменение списка и снимает отметку о несинхронизированной правке.
    func saveListChange(animeID: Int, list: AnimeListKind?, library: LibraryStore) async {
        if await setList(animeID: animeID, list: list) {
            library.markListSynced(id: animeID)
        }
    }
}

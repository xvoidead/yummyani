import Foundation
import WebKit

/// Сетевой фильтр рекламы для встроенных плееров Kodik и CDNVideoHub.
///
/// Плееры получают рекламный ролик отдельными запросами: VAST/VPAID-манифест,
/// ролик adfox, трекеры рекламных сетей. `WKContentRuleList` отбрасывает эти
/// запросы до сети, поэтому реклама не загружается и плеер сразу запускает
/// серию. Медиа и постеры (`*.solodcdn.com`, `*.kodikres.com`,
/// `runtime.strm.yandex.ru`) не блокируются.
enum AdBlocker {
    static let ruleListIdentifier = "YummyAniAdRules"

    private static var cached: WKContentRuleList?
    private static var isCompiling = false
    private static var waiting: [(WKContentRuleList?) -> Void] = []

    /// Уже скомпилированные правила, если WebKit успел их подготовить.
    static var rules: WKContentRuleList? { cached }

    /// Компилирует правила. WebKit делает это асинхронно и кэширует набор
    /// на диске, поэтому повторные запуски обходятся без работы.
    static func prepare(completion: ((WKContentRuleList?) -> Void)? = nil) {
        if let cached {
            completion?(cached)
            return
        }

        if let completion {
            waiting.append(completion)
        }
        guard !isCompiling else { return }
        isCompiling = true

        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: ruleListIdentifier,
            encodedContentRuleList: rulesJSON
        ) { list, error in
            DispatchQueue.main.async {
                isCompiling = false
                if let list {
                    cached = list
                } else if let error {
                    #if DEBUG
                    print("AdBlocker: \(error.localizedDescription)")
                    #endif
                }

                let callbacks = waiting
                waiting.removeAll()
                callbacks.forEach { $0(list) }
            }
        }
    }

    /// Правила в формате Safari Content Blocker. `url-filter` ищет подстроку
    /// адреса, `url-filter-is-case-sensitive` отключает регистр.
    private static let rulesJSON = #"""
    [
      { "trigger": { "url-filter": "moviead55\\.ru", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "buzzoola\\.com", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "snsv\\.ru", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "skcrtxr\\.com", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "dfn-network\\.pro", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "bracdn\\.online", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "aidata\\.io", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "top-fwz1\\.mail\\.ru", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "(cm|api|static)\\.a\\.mts\\.ru", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "cm\\.g\\.doubleclick\\.net", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "an\\.yandex\\.ru", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "pagead2\\.googlesyndication\\.com", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "weborama-tech\\.ru", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "kodikres\\.com/(a-e|p-e|a-d-e)/", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "//(ya|yandex)\\.ru/(ads/)?adfox/", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "adfoxui", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } },
      { "trigger": { "url-filter": "adsbygoogle\\.js", "url-filter-is-case-sensitive": false }, "action": { "type": "block" } }
    ]
    """#
}

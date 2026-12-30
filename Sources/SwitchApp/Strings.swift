import Foundation

/// Надписи программы. Язык берём из системы; если она не на украинском и не на русском, показываем английский.
enum UILang: String, CaseIterable {
    case en, uk, ru
    var name: String { ["en": "English", "uk": "Українська", "ru": "Русский"][rawValue]! }
    static func system(_ preferred: [String] = Locale.preferredLanguages) -> UILang {
        preferred.first.flatMap { UILang(rawValue: String($0.prefix(2))) } ?? .en
    }
}

struct Strings {
    let works, needLayouts, noData, needAccess, rival, otherLayout: String
    let openAccess, quitRival, auto, ruUk, skipApp, hintOption, hintUndo, hintShift, login, language, asSystem, thanks, quit: String

    static let all: [UILang: Strings] = [
        .en: Strings(works: "%@ is on", needLayouts: "Turn on at least two layouts: English, Ukrainian or Russian", noData: "Dictionaries are missing. Please reinstall the app",
                     needAccess: "Accessibility access is needed", rival: "Paused: %@ is running", otherLayout: "Paused: a different layout is selected",
                     openAccess: "Open access settings…", quitRival: "Quit %@ and start", auto: "Fix words automatically", ruUk: "Tell Ukrainian and Russian apart", skipApp: "Don’t fix in “%@”",
                     hintOption: "Option: next language", hintUndo: "Option right after a fix: bring back what I typed", hintShift: "Shift twice: rewrite the last word or the selection",
                     login: "Open at login", language: "Menu language", asSystem: "Same as system", thanks: "Say thanks…", quit: "Quit"),
        .uk: Strings(works: "%@ працює", needLayouts: "Увімкніть щонайменше дві розкладки: англійську, українську або російську", noData: "Не знайдено словники, перевстановіть програму",
                     needAccess: "Потрібен доступ у розділі «Доступність»", rival: "На паузі: працює %@", otherLayout: "На паузі: вибрано іншу розкладку",
                     openAccess: "Відкрити параметри доступу…", quitRival: "Закрити %@ і почати", auto: "Виправляти автоматично", ruUk: "Розрізняти українську й російську", skipApp: "Не виправляти в «%@»",
                     hintOption: "Option: наступна мова", hintUndo: "Option одразу після виправлення: повернути набране", hintShift: "Shift двічі: переписати останнє слово або виділене",
                     login: "Запускати під час входу", language: "Мова меню", asSystem: "Як у системі", thanks: "Подякувати…", quit: "Завершити"),
        .ru: Strings(works: "%@ работает", needLayouts: "Включите хотя бы две раскладки: английскую, украинскую или русскую", noData: "Не найдены словари, переустановите программу",
                     needAccess: "Нужен «Универсальный доступ»", rival: "На паузе: запущена программа %@", otherLayout: "На паузе: выбрана другая раскладка",
                     openAccess: "Открыть настройки доступа…", quitRival: "Закрыть %@ и начать", auto: "Исправлять само", ruUk: "Различать украинский и русский", skipApp: "Не исправлять в «%@»",
                     hintOption: "Option: следующий язык", hintUndo: "Option сразу после исправления: вернуть набранное", hintShift: "Shift дважды: переписать последнее слово или выделенное",
                     login: "Запускать при входе", language: "Язык меню", asSystem: "Как в системе", thanks: "Сказать спасибо…", quit: "Выйти")]
}

extension String { func with(_ x: String) -> String { replacingOccurrences(of: "%@", with: x) } }

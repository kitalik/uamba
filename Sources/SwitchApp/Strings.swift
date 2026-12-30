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
    let openAccess, quitRival, auto, ruUk, skipApp, hintOption, hintUndo, hintShift, login, language, asSystem, updates, thanks, quit: String
    // Окно первого запуска
    let moveTitle, moveText, moveButton, layoutsTitle, layoutsText, layoutsButton: String
    let accessTitle, accessText, accessButton, accessWait, accessNote, rivalTitle, rivalText: String
    let readyTitle, readyText, readyNote, solvedTitle, solvedText, done: String

    static let all: [UILang: Strings] = [
        .en: Strings(works: "%@ is on", needLayouts: "Turn on at least two layouts: English, Ukrainian or Russian", noData: "Dictionaries are missing. Please reinstall the app",
                     needAccess: "Accessibility access is needed", rival: "Paused: %@ is running", otherLayout: "Paused: a different layout is selected",
                     openAccess: "Open access settings…", quitRival: "Quit %@ and start", auto: "Fix words automatically", ruUk: "Tell Ukrainian and Russian apart", skipApp: "Don’t fix in “%@”",
                     hintOption: "Option: next language", hintUndo: "Option right after a fix: bring back what I typed", hintShift: "Shift twice: rewrite the last word or the selection",
                     login: "Open at login", language: "Menu language", asSystem: "Same as system", updates: "Check for updates… (you have %@)", thanks: "Say thanks…", quit: "Quit",
                     moveTitle: "Move UAmba first", moveText: "Drag it onto the Applications folder and open it from there. It can’t keep running from here.", moveButton: "Quit UAmba",
                     layoutsTitle: "Add a second layout", layoutsText: "Add English, Ukrainian or Russian. UAmba only switches between layouts you have on this Mac.", layoutsButton: "Open Keyboard settings",
                     accessTitle: "One step left", accessText: "To fix words, UAmba has to see the keys you press. Turn it on in the Accessibility list.", accessButton: "Open settings",
                     accessWait: "Find UAmba in the list and turn on its switch. macOS may ask for your password.", accessNote: "What you type isn’t saved and never goes online.",
                     rivalTitle: "%@ is running", rivalText: "Two switchers would keep fixing each other’s words. Quit %@, and UAmba will start.",
                     readyTitle: "It’s on. Try it", readyText: "Type %@ below", readyNote: "For settings, click the letters at the top of the screen.",
                     solvedTitle: "It works!", solvedText: "UAmba does the same in your other apps.", done: "Done"),
        .uk: Strings(works: "%@ працює", needLayouts: "Увімкніть щонайменше дві розкладки: англійську, українську або російську", noData: "Не знайдено словники, перевстановіть програму",
                     needAccess: "Потрібен доступ у розділі «Доступність»", rival: "На паузі: працює %@", otherLayout: "На паузі: вибрано іншу розкладку",
                     openAccess: "Відкрити параметри доступу…", quitRival: "Закрити %@ і почати", auto: "Виправляти автоматично", ruUk: "Розрізняти українську й російську", skipApp: "Не виправляти в «%@»",
                     hintOption: "Option: наступна мова", hintUndo: "Option одразу після виправлення: повернути набране", hintShift: "Shift двічі: переписати останнє слово або виділене",
                     login: "Запускати під час входу", language: "Мова меню", asSystem: "Як у системі", updates: "Перевірити оновлення… (у вас %@)", thanks: "Подякувати…", quit: "Завершити",
                     moveTitle: "Спершу перенесіть UAmba", moveText: "Перетягніть її на папку «Програми» й запустіть звідти. З цього місця вона не зможе працювати постійно.", moveButton: "Закрити UAmba",
                     layoutsTitle: "Потрібна друга розкладка", layoutsText: "Додайте українську, англійську або російську. UAmba перемикає лише ті розкладки, які є на цьому Mac.", layoutsButton: "Відкрити параметри клавіатури",
                     accessTitle: "Залишився один крок", accessText: "Щоб виправляти слова, UAmba має бачити натискання клавіш. Увімкніть її у списку «Доступність».", accessButton: "Відкрити параметри",
                     accessWait: "Знайдіть у списку UAmba й увімкніть перемикач. macOS може попросити пароль.", accessNote: "Набране не зберігається й не потрапляє в інтернет.",
                     rivalTitle: "Працює %@", rivalText: "Два перемикачі виправлятимуть слова один за одним. Закрийте %@, і UAmba почне працювати.",
                     readyTitle: "Готово, спробуйте", readyText: "Наберіть нижче %@", readyNote: "Щоб відкрити меню, натисніть літери вгорі екрана.",
                     solvedTitle: "Вийшло!", solvedText: "Так само UAmba працює і в інших програмах.", done: "Готово"),
        .ru: Strings(works: "%@ работает", needLayouts: "Включите хотя бы две раскладки: английскую, украинскую или русскую", noData: "Не найдены словари, переустановите программу",
                     needAccess: "Нужен «Универсальный доступ»", rival: "На паузе: запущена программа %@", otherLayout: "На паузе: выбрана другая раскладка",
                     openAccess: "Открыть настройки доступа…", quitRival: "Закрыть %@ и начать", auto: "Исправлять само", ruUk: "Различать украинский и русский", skipApp: "Не исправлять в «%@»",
                     hintOption: "Option: следующий язык", hintUndo: "Option сразу после исправления: вернуть набранное", hintShift: "Shift дважды: переписать последнее слово или выделенное",
                     login: "Запускать при входе", language: "Язык меню", asSystem: "Как в системе", updates: "Проверить обновления… (у вас %@)", thanks: "Сказать спасибо…", quit: "Выйти",
                     moveTitle: "Сначала перенесите UAmba", moveText: "Перетащите её на папку «Программы» и запустите оттуда. Из этого места она не сможет работать постоянно.", moveButton: "Закрыть UAmba",
                     layoutsTitle: "Нужна вторая раскладка", layoutsText: "Добавьте украинскую, английскую или русскую. UAmba переключает только те раскладки, которые есть на этом Mac.", layoutsButton: "Открыть настройки клавиатуры",
                     accessTitle: "Остался один шаг", accessText: "Чтобы исправлять слова, UAmba должна видеть нажатия клавиш. Включите её в списке «Универсальный доступ».", accessButton: "Открыть настройки",
                     accessWait: "Найдите в списке UAmba и включите переключатель. macOS может попросить пароль.", accessNote: "Набранное не сохраняется и не уходит в интернет.",
                     rivalTitle: "Работает %@", rivalText: "Два переключателя будут исправлять слова друг за другом. Закройте %@, и UAmba начнёт работать.",
                     readyTitle: "Готово, попробуйте", readyText: "Наберите ниже %@", readyNote: "Чтобы открыть меню, нажмите буквы вверху экрана.",
                     solvedTitle: "Получилось!", solvedText: "Так же UAmba работает и в других программах.", done: "Готово")]
}

extension String { func with(_ x: String) -> String { replacingOccurrences(of: "%@", with: x) } }

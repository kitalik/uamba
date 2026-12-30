import AppKit
import Combine
import SwiftUI
import SwitchKit

/// Чего не хватает, чтобы программа заработала. Окно показывает по одному шагу.
enum Step: Equatable { case move, layouts, access, rival(String), ready }

final class WelcomeModel: ObservableObject {
    @Published var step: Step = .access
    @Published var t: Strings
    @Published var typed = ""
    @Published var asked = false          // настройки уже открыты, ждём, пока включат переключатель
    @Published var login = false
    @Published var rivalIcon: NSImage?
    /// Что набрать в английской раскладке и что должно получиться. nil, если английской раскладки нет.
    @Published var demo: (type: String, get: String)?
    var solved: Bool { demo.map { typed.lowercased().contains($0.get) } ?? true }
    var action: () -> Void = {}
    var setLogin: (Bool) -> Void = { _ in }
    init(_ t: Strings) { self.t = t }
}

/// Окно первого запуска: ведёт от «дайте доступ» до первого исправленного слова.
final class WelcomeWindow {
    let model: WelcomeModel
    let window: NSWindow
    /// Пока окно открыто, проверяем доступ чаще обычного.
    var poll: () -> Void = {}
    var onReady: () -> Void = {}
    private var timer: Timer?
    var isVisible: Bool { window.isVisible }

    init(_ t: Strings) {
        model = WelcomeModel(t)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 500), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = appName
        window.titleVisibility = .hidden; window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true; window.isReleasedWhenClosed = false
        let v = NSHostingView(rootView: WelcomeView(m: model))
        v.sizingOptions = []      // размер задаёт окно, иначе к нему прибавится высота заголовка
        window.contentView = v
    }
    func show(_ s: Step) {
        model.step = s; model.asked = false; model.typed = ""
        window.level = .normal; window.center()
        forward()
        if s == .ready { onReady() }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] x in
            guard let self, self.window.isVisible else { x.invalidate(); return }
            self.poll()
        }
    }
    func update(_ s: Step) {
        guard window.isVisible, s != model.step else { return }
        withAnimation(.easeOut(duration: 0.25)) { model.step = s; model.asked = false }
        window.level = .normal
        if s == .ready { window.center(); forward(); onReady() }
    }
    func close() { window.close() }
    /// Встать сбоку поверх настроек, чтобы было видно и их, и подсказку.
    func stepAside() {
        model.asked = true
        window.level = .floating
        if let v = (window.screen ?? .main)?.visibleFrame {
            window.setFrameOrigin(NSPoint(x: v.maxX - window.frame.width - 20, y: v.midY - window.frame.height / 2))
        }
    }
    private func forward() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil); window.orderFrontRegardless()
    }
}

private let brand = Color(red: 0.13, green: 0.36, blue: 1)

struct WelcomeView: View {
    @ObservedObject var m: WelcomeModel
    @FocusState private var typing: Bool

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 92, height: 92).padding(.top, 44)
            Text(title).font(.system(size: 24, weight: .bold)).multilineTextAlignment(.center).padding(.top, 12)
            Text(LocalizedStringKey(text)).font(.system(size: 14)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .lineSpacing(2).fixedSize(horizontal: false, vertical: true).frame(minHeight: 58, alignment: .top).padding(.top, 8)
            Spacer(minLength: 14)
            picture
            Spacer(minLength: 14)
            controls
            Text(note).font(.system(size: 12)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).frame(minHeight: 32, alignment: .top).padding(.top, 12)
        }
        .padding(.horizontal, 36).padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [brand.opacity(0.16), .clear], startPoint: .top, endPoint: .center))
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea()
    }

    private var title: String {
        switch m.step {
        case .move: m.t.moveTitle
        case .layouts: m.t.layoutsTitle
        case .access: m.t.accessTitle
        case .rival(let n): m.t.rivalTitle.with(n)
        case .ready: m.demo != nil && m.solved ? m.t.solvedTitle : m.t.readyTitle
        }
    }
    private var text: String {
        switch m.step {
        case .move: m.t.moveText
        case .layouts: m.t.layoutsText
        case .access: m.asked ? m.t.accessWait : m.t.accessText
        case .rival(let n): m.t.rivalText.with(n)
        case .ready: m.solved ? m.t.solvedText : m.t.readyText.with("**\(m.demo?.type ?? "")**")
        }
    }
    private var note: String {
        switch m.step {
        case .access: m.t.accessNote
        case .ready: m.t.readyNote
        default: ""
        }
    }
    private var button: String {
        switch m.step {
        case .move: m.t.moveButton
        case .layouts: m.t.layoutsButton
        case .access: m.t.accessButton
        case .rival(let n): m.t.quitRival.with(n)
        case .ready: m.t.done
        }
    }

    @ViewBuilder private var picture: some View {
        switch m.step {
        case .move:
            HStack(spacing: 18) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 60, height: 60)
                Image(systemName: "arrow.right").font(.system(size: 22, weight: .semibold)).foregroundStyle(brand)
                Image(nsImage: NSWorkspace.shared.icon(forFile: "/Applications")).resizable().frame(width: 64, height: 64)
            }
        case .layouts:
            HStack(spacing: 10) { ForEach(["EN", "UA", "RU"], id: \.self) { Key($0) } }
        case .access:
            // Строка из системных настроек: ровно то, что нужно найти и включить.
            HStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 32, height: 32)
                Text(appName).font(.system(size: 15))
                Spacer()
                Hint()
            }
            .padding(.horizontal, 16).frame(height: 56).modifier(Card())
        case .rival:
            HStack(spacing: 18) {
                if let i = m.rivalIcon { Image(nsImage: i).resizable().frame(width: 60, height: 60).opacity(0.45) }
                Image(systemName: "arrow.right").font(.system(size: 22, weight: .semibold)).foregroundStyle(brand)
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 60, height: 60)
            }
        case .ready:
            if let d = m.demo {
                HStack(spacing: 10) {
                    TextField("", text: $m.typed, prompt: Text(d.type)).textFieldStyle(.plain).font(.system(size: 22, weight: .medium))
                        .autocorrectionDisabled().focused($typing)
                    if m.solved { Image(systemName: "checkmark.circle.fill").font(.system(size: 22)).foregroundStyle(.green).transition(.scale) }
                }
                .padding(.horizontal, 18).frame(height: 56).modifier(Card(line: m.solved ? .green : brand))
                .onAppear { DispatchQueue.main.async { typing = true } }
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: m.solved)
            }
        }
    }
    @ViewBuilder private var controls: some View {
        VStack(spacing: 14) {
            if m.step == .ready {
                Toggle(m.t.login, isOn: Binding(get: { m.login }, set: { m.setLogin($0) })).toggleStyle(.checkbox).font(.system(size: 13))
            }
            // Enter закрывает окно только после удачной пробы, иначе он сработал бы посреди слова.
            Button(action: m.action) { Text(button) }.buttonStyle(Main())
                .keyboardShortcut(m.step == .ready && !m.solved ? nil : .defaultAction)
        }
    }
}

/// Синяя и тогда, когда впереди окно настроек: стандартная кнопка в неактивном окне сереет.
private struct Main: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 14, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 38)
            .background(RoundedRectangle(cornerRadius: 10).fill(brand.opacity(c.isPressed ? 0.75 : 1))).contentShape(Rectangle())
    }
}
private struct Card: ViewModifier {
    var line: Color = Color(nsColor: .separatorColor)
    func body(content: Content) -> some View {
        content.background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(line, lineWidth: line == Color(nsColor: .separatorColor) ? 1 : 2))
    }
}
private struct Key: View {
    let s: String
    init(_ s: String) { self.s = s }
    var body: some View { Text(s).font(.system(size: 17, weight: .semibold)).frame(width: 64, height: 52).modifier(Card()) }
}
/// Нарисованный переключатель, который сам себя включает.
private struct Hint: View {
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var on = false
    private let tick = Timer.publish(every: 1.3, on: .main, in: .common).autoconnect()
    var body: some View {
        Capsule().fill(on || still ? brand : Color(nsColor: .quaternaryLabelColor)).frame(width: 44, height: 26)
            .overlay(alignment: on || still ? .trailing : .leading) { Circle().fill(.white).shadow(color: .black.opacity(0.2), radius: 1, y: 1).padding(2.5) }
            .animation(.easeInOut(duration: 0.25), value: on)
            .onReceive(tick) { _ in on.toggle() }
            .accessibilityHidden(true)
    }
}

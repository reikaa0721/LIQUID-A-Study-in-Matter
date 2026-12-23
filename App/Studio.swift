import SwiftUI
import Observation

@Observable final class Settings {
    var material = 0
    var gravity: Float = 1
    var viscosity: Float = 1
    var tension: Float = 1
    var light: Float = 1
    var strength: Float = 1
    var reverie = false
    var camera = false
    var cameraFailure = false
    var resetID = 0
    var daylight = UserDefaults.standard.bool(forKey: "daylight") {
        didSet { UserDefaults.standard.set(daylight, forKey: "daylight") }
    }
    var sound = UserDefaults.standard.object(forKey: "sound") as? Bool ?? true {
        didSet { UserDefaults.standard.set(sound, forKey: "sound") }
    }
    var haptics = UserDefaults.standard.object(forKey: "haptics") as? Bool ?? true {
        didSet { UserDefaults.standard.set(haptics, forKey: "haptics") }
    }

    func restoreParameters() {
        gravity = 1
        viscosity = 1
        tension = 1
        light = 1
        strength = 1
    }
}

private func copyForLocale(_ english: String, _ chinese: String) -> String {
    Locale.preferredLanguages.first?.hasPrefix("zh") == true ? chinese : english
}

private enum Panel: Int, Identifiable {
    case material, laboratory
    var id: Int { rawValue }
}

private let names = ["Crystal", "Mercury", "Prism", "Phantom"]

struct Studio: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @AppStorage("introduced") private var introduced = false
    @State private var settings = Settings()
    @State private var visible = true
    @State private var exitTip = false
    @State private var activity = 0
    @State private var panel: Panel?

    private var motion: Animation {
        reduceMotion ? .easeOut(duration: 0.18) : .spring(duration: 0.42, bounce: 0.12)
    }

    private func wake() {
        guard !settings.reverie else { return }
        activity &+= 1
        withAnimation(motion) { visible = true }
    }

    private func leaveReverie() {
        guard settings.reverie else { return }
        settings.reverie = false
        exitTip = false
        wake()
    }

    var body: some View {
        ZStack {
            CanvasView(settings: settings, onTouch: wake)
                .ignoresSafeArea()
                .simultaneousGesture(TapGesture(count: 2).onEnded { leaveReverie() })
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("studio.canvas")
                .accessibilityLabel(settings.reverie ? "Reverie" : names[settings.material])
                .accessibilityHint(settings.reverie
                    ? copyForLocale("Double-tap to leave Reverie", "轻点两下退出 Reverie")
                    : copyForLocale("Tilt or shake your device", "倾斜或摇动设备"))
                .accessibilityAction { leaveReverie() }

            if visible && !settings.reverie {
                VStack(spacing: 0) {
                    header
                    Spacer()
                    if !introduced {
                        tip(copyForLocale("Tilt, drag or shake", "倾斜、拖动或轻摇手机"))
                            .padding(.bottom, 20)
                    }
                    dock
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 14)
                .transition(.opacity)
            }
            if exitTip {
                VStack {
                    Spacer()
                    tip(copyForLocale("Double-tap to leave Reverie", "轻点两下退出 Reverie"))
                        .padding(.bottom, 26)
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .preferredColorScheme(settings.daylight ? .light : .dark)
        .alert(copyForLocale("Camera unavailable", "无法使用相机"), isPresented: $settings.cameraFailure) {
            Button(copyForLocale("OK", "好"), role: .cancel) {}
        } message: {
            Text(copyForLocale("Check Camera access in Settings. Studio lighting is still available.", "请在设置中检查相机权限。仍可继续使用模拟光照。"))
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: voiceOver) { wake() }
        .task(id: activity) {
            do {
                try await Task.sleep(for: .seconds(exitTip ? 3 : 6))
                withAnimation(motion) {
                    introduced = true
                    exitTip = false
                }
                #if targetEnvironment(simulator)
                if ProcessInfo.processInfo.arguments.contains("-keepControls") { return }
                #endif
                if panel == nil && !voiceOver {
                    withAnimation(.easeOut(duration: 0.65)) { visible = false }
                }
            } catch { return }
        }
        .sheet(item: $panel, onDismiss: wake) { selection in
            ExperimentPanel(settings: settings, panel: selection)
        }
    }

    private func tip(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 17)
            .padding(.vertical, 10)
            .background(.thinMaterial, in: Capsule())
            .allowsHitTesting(false)
    }

    private var header: some View {
        HStack {
            Text("LIQUID")
                .font(.system(size: 15, weight: .semibold))
                .tracking(4.5)
                .shadow(color: settings.daylight ? .white : .black, radius: 6)
                .allowsHitTesting(false)
            Spacer()
            Menu {
                Button {
                    wake()
                    withAnimation(motion) { settings.daylight.toggle() }
                } label: {
                    Label(settings.daylight
                        ? copyForLocale("Dark studio", "深色环境")
                        : copyForLocale("Light studio", "浅色环境"),
                          systemImage: settings.daylight ? "moon" : "sun.max")
                }
                Toggle(isOn: $settings.camera) {
                    Label(copyForLocale("Camera refraction", "相机折射"), systemImage: "camera")
                }
                Toggle(isOn: $settings.sound) {
                    Label(copyForLocale("Sound", "声音"), systemImage: "speaker.wave.2")
                }
                Toggle(isOn: $settings.haptics) {
                    Label(copyForLocale("Haptics", "触感反馈"), systemImage: "waveform")
                }
                Divider()
                Button {
                    wake()
                    settings.resetID &+= 1
                } label: {
                    Label(copyForLocale("Reset droplets", "重置液滴"), systemImage: "arrow.counterclockwise")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: Circle())
            }
            .tint(.primary)
            .accessibilityLabel(copyForLocale("Studio options", "环境选项"))
            .accessibilityIdentifier("studio.options")
        }
    }

    private var dock: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    panel = .material
                } label: {
                    HStack(spacing: 9) {
                        Sample(index: settings.material).frame(width: 30, height: 30)
                        Text(names[settings.material])
                            .font(.body.weight(.medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .contentTransition(.opacity)
                        Image(systemName: "chevron.up").font(.caption2.bold())
                    }
                    .padding(.leading, 12)
                    .padding(.trailing, 17)
                    .frame(height: 54)
                    .contentShape(Capsule())
                }
                .glassEffect(.regular.interactive(), in: Capsule())
                .accessibilityHint(copyForLocale("Choose material", "切换材质"))
                .accessibilityIdentifier("studio.material")

                Button {
                    panel = .laboratory
                } label: {
                    Image(systemName: "slider.horizontal.3").frame(width: 54, height: 54)
                }
                .glassEffect(.regular.interactive(), in: Circle())
                .accessibilityLabel(copyForLocale("Laboratory", "实验室"))
                .accessibilityIdentifier("studio.lab")

                Button {
                    activity &+= 1
                    withAnimation(motion) {
                        settings.reverie = true
                        visible = false
                        exitTip = true
                    }
                } label: {
                    Image(systemName: "moon.stars").frame(width: 54, height: 54)
                }
                .glassEffect(.regular.interactive(), in: Circle())
                .accessibilityLabel("Reverie")
                .accessibilityIdentifier("studio.reverie")
                .accessibilityHint(copyForLocale("Start meditation", "进入冥想模式"))
            }
            .font(.title3)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .buttonStyle(.plain)
        }
    }
}

private struct ExperimentPanel: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var settings: Settings
    let panel: Panel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: panel == .material ? 6 : 15) {
                    if panel == .material {
                        ForEach(names.indices, id: \.self) { index in
                            choice(index)
                        }
                    } else {
                        parameter(copyForLocale("Gravity", "重力"), "arrow.down", $settings.gravity)
                            .accessibilityIdentifier("panel.gravity")
                        parameter(copyForLocale("Viscosity", "黏度"), "drop", $settings.viscosity)
                        parameter(copyForLocale("Surface tension", "表面张力"), "circle.dotted", $settings.tension)
                        parameter(copyForLocale("Light", "光照"), "sun.max", $settings.light)
                        parameter(copyForLocale("Touch", "交互强度"), "hand.draw", $settings.strength)
                    }
                }
                .padding(.horizontal, panel == .material ? 16 : 26)
                .padding(.vertical, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(panel == .material
                ? copyForLocale("Material", "材质")
                : copyForLocale("Laboratory", "实验室"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if panel == .laboratory {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            withAnimation(.easeOut(duration: 0.2)) { settings.restoreParameters() }
                        } label: {
                            Label(copyForLocale("Reset parameters", "恢复默认参数"), systemImage: "arrow.counterclockwise")
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: {
                        Label(copyForLocale("Done", "完成"), systemImage: "checkmark")
                    }
                    .accessibilityIdentifier("panel.done")
                }
            }
        }
        .presentationDetents([.height(panel == .material ? 386 : 488), .large])
        .presentationDragIndicator(.visible)
        .presentationBackgroundInteraction(.enabled)
        .preferredColorScheme(settings.daylight ? .light : .dark)
    }

    private func parameter(_ title: String, _ symbol: String, _ value: Binding<Float>) -> some View {
        VStack(spacing: 4) {
            HStack {
                Label(title, systemImage: symbol)
                Spacer()
                Text(value.wrappedValue, format: .percent.precision(.fractionLength(0)))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .font(.subheadline.weight(.medium))
            .accessibilityHidden(true)
            Slider(value: value, in: 0...2, step: 0.01)
                .tint(.primary)
                .accessibilityLabel(title)
                .accessibilityValue(Text(value.wrappedValue, format: .percent.precision(.fractionLength(0))))
        }
    }

    private func choice(_ index: Int) -> some View {
        let descriptions = [
            copyForLocale("Clear refraction", "水晶 · 清透折射"),
            copyForLocale("Heavy, mirrored metal", "水银 · 厚重镜面"),
            copyForLocale("Iridescent film", "棱镜 · 薄膜虹彩"),
            copyForLocale("Light from within", "幻影 · 内部流光")
        ]
        let selected = index == settings.material
        return Button {
            settings.material = index
            dismiss()
        } label: {
            HStack(spacing: 15) {
                Sample(index: index).frame(width: 43, height: 43)
                VStack(alignment: .leading, spacing: 3) {
                    Text(names[index]).font(.headline)
                    Text(descriptions[index]).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                if selected { Image(systemName: "checkmark").font(.body.bold()) }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(.primary.opacity(selected ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 22))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("panel.material.\(index)")
    }
}

// The tiny samples use the same highlight placement so their finishes read as a set.
private struct Sample: View {
    let index: Int

    private var finish: AnyShapeStyle {
        let horizon = UnitPoint(x: 0.4, y: 0.9)
        switch index {
        case 1:
            return AnyShapeStyle(LinearGradient(
                stops: [.init(color: .black, location: 0), .init(color: .white, location: 0.39),
                        .init(color: .black, location: 0.45), .init(color: .gray, location: 0.7),
                        .init(color: .white, location: 0.85), .init(color: .black, location: 1)],
                startPoint: .topTrailing, endPoint: .bottomLeading))
        case 2:
            return AnyShapeStyle(AngularGradient(
                colors: [.cyan, .indigo, .pink, .orange, .mint, .cyan], center: horizon))
        case 3:
            return AnyShapeStyle(LinearGradient(
                colors: [.indigo, .purple, .cyan, .mint, .indigo],
                startPoint: .topTrailing, endPoint: .bottomLeading))
        default:
            return AnyShapeStyle(LinearGradient(
                colors: [.white, .gray, .black, Color(red: 0.6, green: 0.83, blue: 0.98), .white],
                startPoint: .topLeading, endPoint: .bottomTrailing))
        }
    }

    var body: some View {
        Circle()
            .fill(finish)
            .overlay {
                GeometryReader { proxy in
                    Circle().fill(RadialGradient(
                        colors: [.white, .white.opacity(0.05), .black.opacity(0.52), .clear],
                        center: UnitPoint(x: 0.31, y: 0.21), startRadius: 0,
                        endRadius: proxy.size.width * 0.78))
                    Capsule().fill(.white.opacity(0.86))
                        .frame(width: proxy.size.width * 0.27, height: proxy.size.height * 0.09)
                        .rotationEffect(.degrees(-32))
                        .position(x: proxy.size.width * 0.30, y: proxy.size.height * 0.21)
                }
            }
            .overlay {
                Circle().strokeBorder(.white.opacity(0.48), lineWidth: 0.6)
            }
            .accessibilityHidden(true)
    }
}

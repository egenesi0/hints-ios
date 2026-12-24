import HintsCore
import MusicKit
import SwiftUI

struct OnboardingView: View {
    private enum Step: Int { case welcome, artists, service, appleMusic }

    @Environment(AppModel.self) private var app
    @State private var step: Step = switch Launch.screen {
    case .onboarding2, .artistsscrolled: .artists
    case .onboarding3: .service
    default: .welcome
    }
    @State private var artists: [String] = [.onboarding2, .artistsscrolled].contains(Launch.screen) ? ["Beach House", "Tame Impala", "Björk"] : []
    @State private var service: MusicService = .appleMusic

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch step {
                case .welcome: WelcomePage()
                case .artists: ArtistPickerView(picks: $artists).hidesContentBehindStatusBar()
                case .service: ServicePickerView(service: $service)
                case .appleMusic: AppleMusicPage()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)

            VStack(spacing: 18) {
                dots
                Button(action: next) { PrimaryLabel(title: buttonTitle) }
                    .primaryButton()
                    .disabled(step == .artists && artists.count < 3)
                if step == .appleMusic { Button("Not Now", action: finish).font(.headline) }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(maxWidth: 560)
        }
        .background(Color.screen)
        .animation(.easeInOut(duration: 0.25), value: step)
        .interactiveDismissDisabled()
        .onAppear { if Launch.screen == nil { service = app.settings.service } }
    }

    private var buttonTitle: LocalizedStringKey {
        switch step {
        case .welcome: "Get Started"
        case .artists: "Continue"
        case .service: "Start Listening"
        case .appleMusic: "Connect Apple Music"
        }
    }

    private var dots: some View {
        HStack(spacing: 8) {
            ForEach(0..<3, id: \.self) { index in
                Circle().fill(index == min(step.rawValue, 2) ? Color.primary : Color(.tertiaryLabel)).frame(width: 8, height: 8)
            }
        }
        .accessibilityHidden(true)
    }

    private func next() {
        switch step {
        case .welcome: step = .artists
        case .artists: step = .service
        case .service:
            if service == .appleMusic, MusicAuthorization.currentStatus == .notDetermined { step = .appleMusic } else { finish() }
        case .appleMusic:
            Task {
                _ = await MusicAuthorization.request()
                finish()
            }
        }
    }

    private func finish() { app.finishOnboarding(artists: artists, service: service) }
}

private struct WelcomePage: View {
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 28) {
            ZStack(alignment: .bottom) {
                Color.mysteryCover.ignoresSafeArea()
                HumView(mood: .wave, size: typeSize.isAccessibilitySize ? 160 : 270, label: String(localized: "Hum, waving hello")).padding(.bottom, 10)
            }
            .frame(maxHeight: 460)
            VStack(spacing: 12) {
                Text("\(Text(verbatim: "hints"))\(Text(verbatim: ".").foregroundStyle(Color.accentColor))")
                    .font(.custom("Syne-ExtraBold", size: 54, relativeTo: .largeTitle))
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityLabel("hints")
                Text("Hi, I'm Hum. I'll play you a song before I tell you whose it is.")
                    .font(.title3)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
            }
            .padding(.horizontal, 32)
            Spacer(minLength: 0)
        }
    }
}

private struct ServicePickerView: View {
    @Binding var service: MusicService
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                HumView(mood: .listening, size: typeSize.isAccessibilitySize ? 120 : 200)
                VStack(spacing: 6) {
                    Text("Where do you listen?").font(.title.bold())
                    Text("I'll open the songs you like there.").foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                VStack(spacing: 0) {
                    ForEach(MusicService.allCases) { option in
                        Button { service = option } label: {
                            HStack {
                                Text(option.localizedName)
                                Spacer()
                                if service == option { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.accentColor) }
                            }
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .frame(minHeight: 56)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(service == option ? .isSelected : [])
                        if option != MusicService.allCases.last { Divider().padding(.leading, 18) }
                    }
                }
                .background(Color.panel, in: .rect(cornerRadius: 26, style: .continuous))
            }
            .padding(.horizontal, 20)
            .padding(.top, 60)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .hidesContentBehindStatusBar()
    }
}

/// Asks before the system does, and says why.
private struct AppleMusicPage: View {
    var body: some View {
        HumMessage(
            mood: .curious, title: "Can I use Apple Music?",
            message: "I'll find songs in its catalog and save the ones you like to a playlist called “hints”. Without it, everything else still works."
        ) { EmptyView() }
    }
}

extension View {
    /// Onboarding has no navigation bar, so without this the text scrolls over the clock.
    func hidesContentBehindStatusBar() -> some View {
        safeAreaInset(edge: .top, spacing: 0) {
            Color.clear.frame(height: 0).background(Color.screen, ignoresSafeAreaEdges: .top)
        }
    }
}

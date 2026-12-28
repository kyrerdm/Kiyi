//
//  ContentView.swift
//  boringNotchApp
//
//  Created by Harsh Vardhan Goswami  on 02/08/24
//  Modified by Richard Kunkli on 24/08/2024.
//

import AVFoundation
import Combine
import Defaults
import KeyboardShortcuts
import SwiftUI
import SwiftUIIntrospect

@MainActor
struct ContentView: View {
    @EnvironmentObject var vm: BoringViewModel
    @ObservedObject var webcamManager = WebcamManager.shared

    @ObservedObject var coordinator = BoringViewCoordinator.shared
    @ObservedObject var musicManager = MusicManager.shared
    @ObservedObject var batteryModel = BatteryStatusViewModel.shared
    @ObservedObject var brightnessManager = BrightnessManager.shared
    @ObservedObject var volumeManager = VolumeManager.shared
    @ObservedObject private var airPods = AdaAirPods.shared
    @ObservedObject private var countdown = KiyiLiveCountdown.shared
    @Default(.kiyiTimerIslandEnabled) private var timerEnabled
    @State private var hoverTask: Task<Void, Never>?
    @State private var isHovering: Bool = false
    @State private var anyDropDebounceTask: Task<Void, Never>?

    @State private var haptics: Bool = false

    @Namespace var albumArtNamespace

    @Default(.useMusicVisualizer) var useMusicVisualizer

    @Default(.showNotHumanFace) var showNotHumanFace
    @Default(.kiyiDesign) private var design
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Default(.kiyiLanguage) private var languageCode
    @Default(.kiyiNoticeStyle) private var noticeStyle
    @Default(.kiyiNoticeText) private var noticeText
    @Default(.kiyiNoticeAnimation) private var noticeAnimated
    @Default(.kiyiNoticeWidth) private var noticeWidth
    @Default(.inlineHUD) private var inlineHUD
    @Default(.closeGestureEnabled) private var swipeToClose
    @Default(.enableGestures) private var enableGestures
    @Default(.useCustomAccentColor) private var useCustomAccent
    @Default(.customAccentColorData) private var accentData

    private var topCornerRadius: CGFloat {
       ((vm.notchState == .open) && Defaults[.cornerRadiusScaling])
                ? cornerRadiusInsets.opened.top
                : cornerRadiusInsets.closed.top
    }

    private var currentNotchShape: NotchShape {
        NotchShape(
            topCornerRadius: topCornerRadius,
            bottomCornerRadius: ((vm.notchState == .open) && Defaults[.cornerRadiusScaling])
                ? cornerRadiusInsets.opened.bottom
                : cornerRadiusInsets.closed.bottom
        )
    }

    private var computedChinWidth: CGFloat {
        var chinWidth: CGFloat = vm.closedNotchSize.width

        if coordinator.expandingView.type == .battery && coordinator.expandingView.show
            && vm.notchState == .closed && Defaults[.showPowerStatusNotifications]
        {
            chinWidth = 640
        } else if (!coordinator.expandingView.show || coordinator.expandingView.type == .music)
            && vm.notchState == .closed && (musicManager.isPlaying || !musicManager.isPlayerIdle)
            && coordinator.musicLiveActivityEnabled && !vm.hideOnClosed
        {
            chinWidth += (2 * max(0, vm.effectiveClosedNotchHeight - 12) + 20)
        } else if !coordinator.expandingView.show && vm.notchState == .closed
            && (!musicManager.isPlaying && musicManager.isPlayerIdle) && Defaults[.showNotHumanFace]
            && !vm.hideOnClosed
        {
            chinWidth += (2 * max(0, vm.effectiveClosedNotchHeight - 12) + 20)
        }

        return chinWidth
    }

    private var timerVisible: Bool {
        timerEnabled && countdown.visible && vm.notchState == .closed && !vm.hideOnClosed
        && !coordinator.sneakPeek.show && !coordinator.expandingView.show
        && airPods.connection == nil && !coordinator.helloAnimationRunning
    }

    private var systemHUDOffset: CGFloat {
        if timerVisible { return 28 }
        guard inlineHUD, compactSystemHUD else { return 0 }
        return design == "flow" ? 0 : InlineHUD.notchCenterOffset
    }

    private var compactSystemHUD: Bool {
        vm.notchState == .closed && coordinator.sneakPeek.show
            && coordinator.sneakPeek.type != .music && coordinator.sneakPeek.type != .battery
    }

    private enum IslandLayout: Equatable {
        case closed(showingNotice: Bool)
        case open(showingHUD: Bool)
    }

    var body: some View {
        let openAnimation = design == "flow" ? Animation.smooth(duration: 0.3, extraBounce: 0) : .easeOut(duration: 0.22)
        let closeAnimation = design == "flow" ? Animation.smooth(duration: 0.22, extraBounce: 0) : .easeOut(duration: 0.18)
        let panelOpen = vm.notchState == .open
        let showingNotice = coordinator.sneakPeek.show
        let layout: IslandLayout = panelOpen ? .open(showingHUD: showingNotice) : .closed(showingNotice: showingNotice)
        let hidden = vm.hideOnClosed || coordinator.privacyPromptVisible
        
        ZStack(alignment: .top) {
            VStack(spacing: 0) {
                let mainLayout = NotchLayout()
                    .frame(alignment: .top)
                    .padding(
                        .horizontal,
                        vm.notchState == .open
                        ? Defaults[.cornerRadiusScaling]
                        ? (cornerRadiusInsets.opened.top) : (cornerRadiusInsets.opened.bottom)
                        : cornerRadiusInsets.closed.bottom
                    )
                    .padding([.horizontal, .bottom], vm.notchState == .open ? 12 : 0)
                    .frame(width: vm.notchState == .open ? vm.notchSize.width : nil,
                           height: vm.notchState == .open ? vm.notchSize.height : nil)
                    .background { AdaNotchSurface(open: vm.notchState == .open || (coordinator.sneakPeek.show && coordinator.sneakPeek.type == .music && Defaults[.sneakPeekStyles] == .standard)) }
                    .clipShape(currentNotchShape)
                    .background(KiyiInteractionRegion(onHoverChange: handleHover) { rect in
                        if hidden { return CGMutablePath() }
                        return currentNotchShape.path(in: rect).cgPath
                    })
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(.black)
                            .frame(height: 1)
                            .padding(.horizontal, topCornerRadius)
                            .allowsHitTesting(false)
                    }
                    .shadow(
                        color: ((vm.notchState == .open || isHovering) && Defaults[.enableShadow])
                            ? .black.opacity(0.38) : .clear, radius: Defaults[.cornerRadiusScaling] ? 7 : 4, y: 2
                    )
                    .padding(
                        .bottom,
                        vm.effectiveClosedNotchHeight == 0 ? 10 : 0
                    )
                
                mainLayout
                    .frame(height: vm.notchState == .open ? vm.notchSize.height : nil)
                    .offset(x: systemHUDOffset)
                    .animation(reduceMotion ? nil : (panelOpen ? openAnimation : closeAnimation), value: layout)
                    .contentShape(currentNotchShape)
                    .onTapGesture {
                        doOpen()
                    }
                    .onReceive(NotificationCenter.default.publisher(for: .sharingDidFinish)) { _ in
                        closeWhenOutside()
                    }
                    .onChange(of: vm.notchState) { _, newState in
                        if newState == .closed { anyDropDebounceTask?.cancel() }
                    }
                    .onChange(of: vm.isBatteryPopoverActive) {
                        if !vm.isBatteryPopoverActive { closeWhenOutside() }
                    }
                    .sensoryFeedback(.alignment, trigger: haptics)
                    .contextMenu {
                        Button("Settings") {
                            DispatchQueue.main.async {
                                SettingsWindowController.shared.showWindow()
                            }
                        }
                        .keyboardShortcut(KeyEquivalent(","), modifiers: .command)
                        //                    Button("Edit") { // Doesnt work....
                        //                        let dn = DynamicNotch(content: EditPanelView())
                        //                        dn.toggle()
                        //                    }
                        //                    .keyboardShortcut("E", modifiers: .command)
                    }
                if vm.chinHeight > 0 {
                    Rectangle()
                        .fill(Color.black.opacity(0.01))
                        .frame(width: computedChinWidth, height: vm.chinHeight)
                }
            }
        }
        .padding(.bottom, 8)
        .frame(maxWidth: vm.hostingSize.width, maxHeight: vm.hostingSize.height, alignment: .top)
        .compositingGroup()
        .background(dragDetector)
        .opacity(hidden ? 0 : 1)
        .allowsHitTesting(!hidden)
        .onChange(of: hidden) { _, hidden in
            if hidden {
                hoverTask?.cancel()
                anyDropDebounceTask?.cancel()
                isHovering = false
                if coordinator.privacyPromptVisible { vm.close() }
            }
        }
        .environment(\.locale, Locale(identifier: languageCode))
        .preferredColorScheme(.dark)
        .tint(useCustomAccent && accentData != nil ? .effectiveAccent : .accentColor)
        .environmentObject(vm)
        .onChange(of: vm.anyDropZoneTargeting) { _, isTargeted in
            anyDropDebounceTask?.cancel()

            if isTargeted {
                if vm.notchState == .closed {
                    coordinator.currentView = .shelf
                    doOpen()
                }
                return
            }

            anyDropDebounceTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }

                if vm.dropEvent {
                    vm.dropEvent = false
                    return
                }

                vm.dropEvent = false
                closeWhenOutside()
            }
        }
    }

    @ViewBuilder
    func NotchLayout() -> some View {
        let trackNotice = coordinator.sneakPeek.show && coordinator.sneakPeek.type == .music
            && vm.notchState == .closed && !vm.hideOnClosed && Defaults[.sneakPeekStyles] == .standard
        let fixedHeader = trackNotice || (coordinator.sneakPeek.show && coordinator.sneakPeek.type != .music
            && vm.notchState == .closed)
        VStack(alignment: .center) {
            VStack(alignment: .center) {
                if coordinator.helloAnimationRunning {
                    Spacer()
                    HelloAnimation(onFinish: {
                        vm.closeHello()
                    }).frame(
                        width: getClosedNotchSize().width,
                        height: 80
                    )
                    .padding(.top, 40)
                    Spacer()
                } else {
                    if inlineHUD && compactSystemHUD {
                        InlineHUD(type: $coordinator.sneakPeek.type, value: $coordinator.sneakPeek.value,
                                  icon: $coordinator.sneakPeek.icon)
                            .transition(.opacity)
                    } else if coordinator.sneakPeek.show, coordinator.sneakPeek.type == .music,
                              Defaults[.sneakPeekStyles] == .standard, vm.notchState == .closed {
                        if noticeStyle == "minimal" {
                            MusicLiveActivity()
                        } else {
                            Color.clear.frame(width: max(0, vm.closedNotchSize.width - 20),
                                              height: vm.effectiveClosedNotchHeight)
                        }
                    } else if let device = airPods.connection, vm.notchState == .closed {
                        KiyiAirPodsConnection(device: device)
                            .id(device["name"])
                            .transition(.opacity)
                    } else if coordinator.expandingView.type == .battery && coordinator.expandingView.show
                        && vm.notchState == .closed && Defaults[.showPowerStatusNotifications]
                    {
                        HStack(spacing: 0) {
                            HStack {
                                Text(batteryModel.statusText)
                                    .font(.subheadline)
                                    .foregroundStyle(.white)
                            }

                            Rectangle()
                                .fill(.black)
                                .frame(width: vm.closedNotchSize.width + 10)

                            HStack {
                                BoringBatteryView(
                                    batteryWidth: 30,
                                    isCharging: batteryModel.isCharging,
                                    isInLowPowerMode: batteryModel.isInLowPowerMode,
                                    isPluggedIn: batteryModel.isPluggedIn,
                                    levelBattery: batteryModel.levelBattery,
                                    isForNotification: true
                                )
                            }
                            .frame(width: 76, alignment: .trailing)
                        }
                        .frame(height: vm.effectiveClosedNotchHeight, alignment: .center)
                      } else if timerVisible {
                          KiyiCountdownIsland()
                      } else if (!coordinator.expandingView.show || coordinator.expandingView.type == .music) && vm.notchState == .closed && (musicManager.isPlaying || !musicManager.isPlayerIdle) && coordinator.musicLiveActivityEnabled && !vm.hideOnClosed {
                          MusicLiveActivity()
                              .frame(alignment: .center)
                      } else if !coordinator.expandingView.show && vm.notchState == .closed && (!musicManager.isPlaying && musicManager.isPlayerIdle) && Defaults[.showNotHumanFace] && !vm.hideOnClosed  {
                          BoringFaceAnimation()
                       } else if vm.notchState == .open {
                           BoringHeader()
                               .frame(height: max(24, vm.effectiveClosedNotchHeight))
                               .background {
                                   KiyiPanelCloseGesture(enabled: swipeToClose && enableGestures && !vm.hideOnClosed,
                                                         threshold: Defaults[.gestureSensitivity]) {
                                       vm.close()
                                   }
                               }
                       } else {
                           Rectangle().fill(.clear).frame(width: vm.closedNotchSize.width - 20, height: vm.effectiveClosedNotchHeight)
                       }

                      if coordinator.sneakPeek.show {
                          if (coordinator.sneakPeek.type != .music) && (coordinator.sneakPeek.type != .battery) && !inlineHUD && vm.notchState == .closed {
                              SystemEventIndicatorModifier(
                                  eventType: $coordinator.sneakPeek.type,
                                  value: $coordinator.sneakPeek.value,
                                  icon: $coordinator.sneakPeek.icon,
                                  sendEventBack: { newVal in
                                      switch coordinator.sneakPeek.type {
                                      case .volume:
                                          VolumeManager.shared.setAbsolute(Float32(newVal))
                                      case .brightness:
                                          BrightnessManager.shared.setAbsolute(value: Float32(newVal))
                                      default:
                                          break
                                      }
                                  }
                              )
                              .padding(.bottom, 10)
                              .padding(.leading, 4)
                              .padding(.trailing, 8)
                          }
                          // Old sneak peek music
                          else if coordinator.sneakPeek.type == .music {
                              if trackNotice {
                                  Group {
                                      if noticeStyle == "minimal" {
                                          KiyiMinimalNotice(title: musicManager.songTitle, artist: musicManager.artistName,
                                                            fontSize: noticeText, animated: noticeAnimated)
                                      } else {
                                          KiyiTrackChangeCard()
                                      }
                                  }
                                      .frame(width: max(vm.closedNotchSize.width + (noticeStyle == "minimal" ? 40 : 0), noticeWidth))
                                      .padding(.horizontal, 8)
                                      .padding(.bottom, 10)
                                      .transition(.opacity.combined(with: .offset(y: -3)))
                              }
                          }
                      }
                  }
              }
              .fixedSize(horizontal: fixedHeader, vertical: fixedHeader)
              .zIndex(2)
            if vm.notchState == .open {
                let tab = coordinator.currentView
                ZStack(alignment: .top) {
                    Group {
                        switch tab {
                        case .home:
                            NotchHomeView(albumArtNamespace: albumArtNamespace)
                        case .shelf:
                            ShelfView()
                        case .calendar:
                            KiyiCalendarPanel()
                        }
                    }
                    .id(tab)
                    .transition(reduceMotion ? .identity : .asymmetric(
                        insertion: .opacity.combined(with: .offset(y: 7)),
                        removal: .opacity.combined(with: .offset(y: -4))
                    ))
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.23), value: tab)
                .zIndex(1)
                .allowsHitTesting(vm.notchState == .open)
            }
        }
        .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText], delegate: GeneralDropTargetDelegate(isTargeted: $vm.generalDropTargeting))
    }

    @ViewBuilder
    func BoringFaceAnimation() -> some View {
        HStack {
            HStack {
                Rectangle()
                    .fill(.clear)
                    .frame(
                        width: max(0, vm.effectiveClosedNotchHeight - 12),
                        height: max(0, vm.effectiveClosedNotchHeight - 12)
                    )
                Rectangle()
                    .fill(.black)
                    .frame(width: vm.closedNotchSize.width - 20)
                MinimalFaceFeatures()
            }
        }.frame(
            height: vm.effectiveClosedNotchHeight,
            alignment: .center
        )
    }

    @ViewBuilder
    func MusicLiveActivity() -> some View {
        HStack {
            Image(nsImage: musicManager.albumArt)
                .resizable()
                .clipped()
                .clipShape(
                    RoundedRectangle(
                        cornerRadius: MusicPlayerImageSizes.cornerRadiusInset.closed)
                )
                .matchedGeometryEffect(id: "albumArt", in: albumArtNamespace)
                .frame(
                    width: max(0, vm.effectiveClosedNotchHeight - 12),
                    height: max(0, vm.effectiveClosedNotchHeight - 12)
                )

            Rectangle()
                .fill(.black)
                .overlay(
                    HStack(alignment: .top) {
                        if coordinator.expandingView.show
                            && coordinator.expandingView.type == .music
                        {
                            MarqueeText(
                                .constant(musicManager.songTitle),
                                textColor: Defaults[.coloredSpectrogram]
                                    ? Color(nsColor: musicManager.avgColor) : Color.gray,
                                minDuration: 0.4,
                                frameWidth: 100
                            )
                            .opacity(
                                (coordinator.expandingView.show
                                    && Defaults[.sneakPeekStyles] == .inline)
                                    ? 1 : 0
                            )
                            Spacer(minLength: vm.closedNotchSize.width)
                            // Song Artist
                            Text(musicManager.artistName)
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .foregroundStyle(
                                    Defaults[.coloredSpectrogram]
                                        ? Color(nsColor: musicManager.avgColor)
                                        : Color.gray
                                )
                                .opacity(
                                    (coordinator.expandingView.show
                                        && coordinator.expandingView.type == .music
                                        && Defaults[.sneakPeekStyles] == .inline)
                                        ? 1 : 0
                                )
                        }
                    }
                )
                .frame(
                    width: (coordinator.expandingView.show
                        && coordinator.expandingView.type == .music
                        && Defaults[.sneakPeekStyles] == .inline)
                        ? 380
                        : vm.closedNotchSize.width
                            + -cornerRadiusInsets.closed.top
                )

            HStack {
                if useMusicVisualizer {
                    Rectangle()
                        .fill(
                            Defaults[.coloredSpectrogram]
                                ? Color(nsColor: musicManager.avgColor).gradient
                                : Color.gray.gradient
                        )
                        .frame(width: 50, alignment: .center)
                        .matchedGeometryEffect(id: "spectrum", in: albumArtNamespace)
                        .mask {
                            AudioSpectrumView(isPlaying: $musicManager.isPlaying)
                                .frame(width: 16, height: 12)
                        }
                } else {
                    LottieAnimationContainer()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(
                width: max(0, vm.effectiveClosedNotchHeight - 12),
                height: max(
                    0,
                    vm.effectiveClosedNotchHeight - 12
                ),
                alignment: .center
            )
        }
        .frame(
            height: vm.effectiveClosedNotchHeight,
            alignment: .center
        )
    }

    @ViewBuilder
    var dragDetector: some View {
        if Defaults[.boringShelf] && vm.notchState == .closed {
            Color.clear
                .frame(width: vm.closedNotchSize.width, height: vm.effectiveClosedNotchHeight)
                .contentShape(Rectangle())
        .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText], isTargeted: $vm.dragDetectorTargeting) { providers in
            vm.dropEvent = true
            ShelfStateViewModel.shared.load(providers)
            return true
        }
        } else {
            EmptyView()
        }
    }

    private func doOpen() {
        guard vm.notchState == .closed else { return }
        hoverTask?.cancel()
        vm.open()
    }

    // MARK: - Hover Management

    private func handleHover(_ presence: KiyiPointerPresence) {
        hoverTask?.cancel()
        isHovering = presence != .outside && !vm.hideOnClosed
        if !isHovering {
            closeWhenOutside()
            return
        }

        if presence == .entered { vm.cancelShortcutClose() }
        guard presence == .entered, canOpenOnHover else { return }
        if Defaults[.enableHaptics] { haptics.toggle() }
        let delay = Defaults[.minimumHoverDuration]
        hoverTask = Task { @MainActor in
            do { try await Task.sleep(for: .seconds(delay)) } catch { return }
            guard !Task.isCancelled, isHovering, canOpenOnHover else { return }
            doOpen()
        }
    }

    private var canOpenOnHover: Bool {
        coordinator.isPresentationReady && vm.notchState == .closed && !vm.hideOnClosed && !coordinator.privacyPromptVisible
            && !compactSystemHUD && NSEvent.pressedMouseButtons == 0 && Defaults[.openNotchOnHover]
    }

    private func closeWhenOutside() {
        guard !isHovering, vm.notchState == .open else { return }
        hoverTask?.cancel()
        hoverTask = Task { @MainActor in
            // Ignore brief losses of the hit region while SwiftUI lays out the panel.
            do { try await Task.sleep(for: .milliseconds(85)) } catch { return }
            guard !Task.isCancelled, !isHovering, !vm.anyDropZoneTargeting,
                  !vm.isBatteryPopoverActive else { return }
            vm.close()
        }
    }
}

struct FullScreenDropDelegate: DropDelegate {
    @Binding var isTargeted: Bool
    let onDrop: () -> Void

    func dropEntered(info _: DropInfo) {
        isTargeted = true
    }

    func dropExited(info _: DropInfo) {
        isTargeted = false
    }

    func performDrop(info _: DropInfo) -> Bool {
        isTargeted = false
        onDrop()
        return true
    }

}

struct GeneralDropTargetDelegate: DropDelegate {
    @Binding var isTargeted: Bool

    func dropEntered(info: DropInfo) {
        isTargeted = true
    }

    func dropExited(info: DropInfo) {
        isTargeted = false
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        return DropProposal(operation: .cancel)
    }

    func performDrop(info: DropInfo) -> Bool {
        return false
    }
}

#Preview {
    let vm = BoringViewModel()
    vm.open()
    return ContentView()
        .environmentObject(vm)
        .frame(width: vm.notchSize.width, height: vm.notchSize.height)
}

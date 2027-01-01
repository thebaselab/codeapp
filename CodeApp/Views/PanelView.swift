//
//  panel.swift
//  Code App
//
//  Created by Ken Chung on 5/12/2020.
//

import SwiftUI
import ios_system

private let PANEL_MINIMUM_HEIGHT: CGFloat = 40
private let PANEL_SNAP_DISTANCE: CGFloat = 40
private let PANEL_TOOLBAR_HEIGHT: CGFloat = 24
private let PANEL_CORNER_RADIUS: CGFloat = 12
private let PANEL_HANDLE_HIT_WIDTH: CGFloat = 44

private struct PanelTabLabel: View {
    let panel: Panel
    @SceneStorage("panel.focusedId") var currentPanelId: String = DefaultUIState.PANEL_FOCUSED_ID

    var body: some View {
        Text(LocalizedStringKey(panel.labelId))
            .textCase(.uppercase)
            .foregroundColor(
                Color.init(
                    id: panel.labelId == currentPanelId
                        ? "panelTitle.activeForeground" : "panelTitle.inactiveForeground")
            )
            .font(.system(size: 12, weight: .light))
            .padding(.leading)
            .onTapGesture {
                currentPanelId = panel.labelId
            }
    }
}

private struct PanelTabs: View {
    @EnvironmentObject var panelManager: PanelManager

    var body: some View {
        ForEach(panelManager.panels, id: \.labelId) { panel in
            PanelTabLabel(panel: panel)

            if let bubbleCount = panelManager.bubbleCount[panel.labelId] {
                Circle()
                    .fill(Color.init(id: "panel.border"))
                    .frame(width: 14, height: 14)
                    .overlay(
                        Text("\(bubbleCount)")
                            .foregroundColor(Color.init(id: "panelTitle.activeForeground"))
                            .font(.system(size: 10))
                    )
            }
        }
    }

}

private struct Implementation: View {

    @EnvironmentObject var panelManager: PanelManager
    @SceneStorage("panel.focusedId") var currentPanelId: String = DefaultUIState.PANEL_FOCUSED_ID

    var currentPanel: Panel? {
        panelManager.panels.first(where: { $0.labelId == currentPanelId })
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                PanelTabs()

                Spacer()

                currentPanel?
                    .toolBarView
                    .padding(.horizontal)
                    .environmentObject(panelManager)
            }.frame(height: PANEL_TOOLBAR_HEIGHT)

            HStack {
                if let currentPanel = currentPanel {
                    currentPanel.mainView
                        .padding(.horizontal)
                } else {
                    Text("Empty Panel")
                }
            }.frame(maxHeight: .infinity)
        }
        .foregroundColor(Color(id: "panelTitle.activeForeground"))
        .font(.system(size: 12, weight: .light))
    }

}

struct PanelView: View {

    @EnvironmentObject var App: MainApp

    @Environment(\.horizontalSizeClass) var horizontalSizeClass

    @SceneStorage("panel.visible") var showsPanel: Bool = DefaultUIState.PANEL_IS_VISIBLE
    @SceneStorage("panel.height") var panelHeight: Double = DefaultUIState.PANEL_HEIGHT

    @SceneStorage("panel.height.restore") var heightToRestore: Double = DefaultUIState.PANEL_HEIGHT

    @Binding var isPanelMaximized: Bool

    @State var showSheet = false
    @State private var currentHeight: CGFloat?
    @State private var dragStartHeight: CGFloat?
    @State private var isClosingFromDrag = false
    @GestureState private var isDragging = false
    @GestureState private var isHandlePressed = false

    let maxHeight: CGFloat

    private var displayedHeight: CGFloat {
        min(currentHeight ?? (isPanelMaximized ? maxHeight : CGFloat(panelHeight)), maxHeight)
    }

    private func handleContains(_ point: CGPoint, geometry: GeometryProxy) -> Bool {
        let frame = geometry.frame(in: .global)
        let handleFrame = CGRect(
            x: frame.midX - PANEL_HANDLE_HIT_WIDTH / 2,
            y: frame.minY,
            width: PANEL_HANDLE_HIT_WIDTH,
            height: frame.height
        )
        return handleFrame.contains(point)
    }

    func toggleMaximized() {
        withAnimation(.easeInOut(duration: 0.2)) {
            if isPanelMaximized {
                let restoredHeight =
                    heightToRestore < maxHeight ? heightToRestore : DefaultUIState.PANEL_HEIGHT
                currentHeight = restoredHeight
                panelHeight = restoredHeight
                isPanelMaximized = false
            } else {
                heightToRestore = displayedHeight
                currentHeight = maxHeight
                panelHeight = maxHeight
                isPanelMaximized = true
            }
        }
    }

    private func finishResizing(proposal: CGFloat, startHeight: CGFloat) {
        let hideThreshold = min(PANEL_MINIMUM_HEIGHT + PANEL_SNAP_DISTANCE, maxHeight / 2)
        let maximizeThreshold = maxHeight - min(PANEL_SNAP_DISTANCE, maxHeight / 2)

        if proposal < hideThreshold {
            isClosingFromDrag = true
            withAnimation(.easeInOut(duration: 0.2)) {
                showsPanel = false
                panelHeight = DefaultUIState.PANEL_HEIGHT
                isPanelMaximized = false
            }
        } else if proposal >= maximizeThreshold {
            if !isPanelMaximized {
                heightToRestore = startHeight
            }
            withAnimation(.easeInOut(duration: 0.2)) {
                currentHeight = maxHeight
                panelHeight = maxHeight
                isPanelMaximized = true
            }
        } else {
            currentHeight = proposal
            panelHeight = proposal
            isPanelMaximized = false
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                ZStack {
                    Color.clear
                    Capsule()
                        .fill(Color.init(id: "panelTitle.inactiveForeground").opacity(0.3))
                        .frame(width: 36, height: 5)
                        .scaleEffect(isHandlePressed ? 1.15 : 1)
                        .animation(.easeInOut(duration: 0.12), value: isHandlePressed)
                        .frame(width: PANEL_HANDLE_HIT_WIDTH, height: geometry.size.height)
                        .contentShape(Rectangle())
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(
                            Text(
                                LocalizedStringKey(
                                    isPanelMaximized ? "panel.restore" : "panel.maximize")
                            )
                        )
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction {
                            toggleMaximized()
                        }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .global)
                        .updating($isDragging) { _, gestureState, _ in
                            gestureState = true
                        }
                        .updating($isHandlePressed) { value, gestureState, _ in
                            gestureState =
                                dragStartHeight == nil
                                && max(
                                    abs(value.translation.width), abs(value.translation.height)
                                ) < 10
                                && handleContains(value.startLocation, geometry: geometry)
                        }
                        .onChanged { value in
                            guard
                                dragStartHeight != nil
                                    || max(
                                        abs(value.translation.width), abs(value.translation.height)
                                    ) >= 10
                            else { return }
                            let startHeight = dragStartHeight ?? displayedHeight
                            dragStartHeight = startHeight
                            currentHeight = min(
                                max(startHeight - value.translation.height, PANEL_MINIMUM_HEIGHT),
                                maxHeight
                            )
                        }
                        .onEnded { value in
                            if let startHeight = dragStartHeight {
                                finishResizing(
                                    proposal: startHeight - value.translation.height,
                                    startHeight: startHeight
                                )
                                dragStartHeight = nil
                            } else if handleContains(value.startLocation, geometry: geometry) {
                                toggleMaximized()
                            }
                        }
                )
            }
            .frame(height: min(32, max(0, displayedHeight - PANEL_TOOLBAR_HEIGHT)))

            Implementation()
        }
        .frame(height: displayedHeight)
        .background(Color.init(id: "editor.background"))
        .cornerRadius(PANEL_CORNER_RADIUS, corners: [.topLeft, .topRight])
        .background(Color.init(id: "editor.background"))
        .overlay(alignment: .top) {
            RoundedCorner(radius: PANEL_CORNER_RADIUS, corners: [.topLeft, .topRight])
                .stroke(Color.init(id: "panel.border"), lineWidth: 1)
                .frame(height: PANEL_CORNER_RADIUS * 2)
                .mask(alignment: .top) {
                    Rectangle().frame(height: PANEL_CORNER_RADIUS)
                }
                .allowsHitTesting(false)
        }
        .onChange(of: panelHeight) { height in
            if dragStartHeight == nil && !isClosingFromDrag {
                currentHeight = height
            }
        }
        .onChange(of: showsPanel) { visible in
            if visible && isClosingFromDrag {
                isClosingFromDrag = false
                currentHeight = panelHeight
            }
        }
        .onChange(of: maxHeight) { height in
            if isPanelMaximized && dragStartHeight == nil {
                currentHeight = height
            }
        }
        .onChange(of: isDragging) { isDragging in
            if !isDragging {
                // Allow onEnded to commit the height before cleaning up a cancelled gesture.
                DispatchQueue.main.async {
                    if !self.isDragging, let startHeight = dragStartHeight {
                        currentHeight = startHeight
                        dragStartHeight = nil
                    }
                }
            }
        }
    }
}

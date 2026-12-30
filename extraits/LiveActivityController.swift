import Foundation
import ActivityKit
import Combine
import OSLog

#if os(iOS)
@MainActor
final class LiveActivityController: ObservableObject, LiveActivityControlling {
    @Published var currentActivity: Activity<KairoWidgetAttributes>?
    
    private var updateTask: Task<Void, Never>?
    
    init() {
        
        if let existingActivity = Activity<KairoWidgetAttributes>.activities.first {
            self.currentActivity = existingActivity
        }
    }
    
    func start(state: LiveActivityState) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        
        if Activity<KairoWidgetAttributes>.activities.isEmpty {
            currentActivity = nil
        }
        
        if currentActivity != nil {
            // Rien à créer, juste update
            return update(state: state)
        }
        
        let attributes = KairoWidgetAttributes(name: "Kairo Timer")
        
        let content = KairoWidgetAttributes.ContentState(
            remaining: state.remaining,
            totalDuration: state.totalDuration,
            endTime: state.endTime,
            currentPhase: state.currentPhase,
            isPaused: state.isPaused,
            nextPhase: state.nextPhase,
            nextPhaseDuration: state.nextPhaseDuration
        )
        
        do {
            let activity = try Activity<KairoWidgetAttributes>.request(
                attributes: attributes,
                content: .init(state: content, staleDate: nil),
                pushType: nil
            )
            self.currentActivity = activity

        } catch {
            Logger.liveActivity.error("Impossible de créer la Live Activity : \(error)")
        }
    }
    
    func update(state: LiveActivityState) {
        guard let activity = currentActivity else {
            return }
        
        let newState = KairoWidgetAttributes.ContentState(
            remaining: state.remaining,
            totalDuration: state.totalDuration,
            endTime: state.endTime,
            currentPhase: state.currentPhase,
            isPaused: state.isPaused,
            nextPhase: state.nextPhase,
            nextPhaseDuration: state.nextPhaseDuration
        )
        
        updateTask?.cancel()

        updateTask = Task {
            // On vérifie si la tâche n'a pas été annulée avant de lancer l'update
            if Task.isCancelled { return }
            
            await activity.update(.init(state: newState, staleDate: nil))
        }
    }
    
    func end(state: LiveActivityState) {
        guard let activity = Activity<KairoWidgetAttributes>.activities.first else { return }
        
        let finalState = KairoWidgetAttributes.ContentState(
            remaining: state.remaining,
            totalDuration: state.totalDuration,
            endTime: state.endTime,
            currentPhase: state.currentPhase,
            isPaused: state.isPaused,
            nextPhase: state.nextPhase,
            nextPhaseDuration: state.nextPhaseDuration
        )
        
        Task {
            await activity.end(.init(state: finalState, staleDate: nil), dismissalPolicy: .immediate)
        }
        
        self.currentActivity = nil
    }
    
    func endAll() async {
        for activity in Activity<KairoWidgetAttributes>.activities {
            // .immediate signifie que l'activité disparaît instantanément
            // sans rester sur l'écran de verrouillage
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}

protocol LiveActivityControlling {
    func start(state: LiveActivityState)
    func update(state: LiveActivityState)
    func end(state: LiveActivityState)
    func endAll() async
}

struct LiveActivityState {
    let remaining: Int
    let totalDuration: Int
    let endTime: Date
    let currentPhase: TimerPhase
    let isPaused: Bool
    let nextPhase: TimerPhase
    let nextPhaseDuration: Int
}
#endif

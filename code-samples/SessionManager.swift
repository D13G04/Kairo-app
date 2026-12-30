import Foundation
import SwiftData
import Combine
import OSLog

@MainActor
class SessionManager {
    private let dataSource = SwiftDataService.shared
    
    private var contextObserver: AnyCancellable?
    
    var currentPhase: Phase?
    var currentSegment: WorkSegment?
    
    private var pendingPhaseUUID: UUID?
    private var pendingSegmentUUID: UUID?
    
    private let minimumSessionDuration: TimeInterval = 60  //sec
    
    init() {
        observeContextChanges()
    }

    func createNewSession(startTime: Date, type: TimerPhase, context: ModelContext?) {
        guard let context = context else { return }
        
        let phase = Phase(phaseType: type,
                          startTime: startTime)
        let segment = WorkSegment(startTime: startTime)
        
        phase.segments = [segment]
        
        dataSource.addPhase(phase, in: context)
        
        self.currentPhase = phase
        self.currentSegment = segment
    }
    
    func endSession(endTime: Date, sessionState: TimerPhase, workType: WorkType?, context: ModelContext?) -> Bool {
        guard let currentPhase = currentPhase else { return false }
        
        var showSavingAlert = false
        let duration = endTime.timeIntervalSince(currentPhase.startTime)
        
        // 60s minimum work time check
        if (duration >= minimumSessionDuration && sessionState == .work) || sessionState != .work{
            currentPhase.endTime = endTime
            
            finishCurrentSegment(with: workType, creatingNewSegment: false, context: context, currentPhaseState: sessionState, workType: workType)
            
            if let context = context {
                try? context.save()
            }
            
        } else {
            #if os(iOS)
            if KairoSettings.shared.showSavingPhaseAlert && AppState.shared.onboardingStep == nil{
                showSavingAlert = true
            }
            #endif
            
            if let context = context {
                dataSource.deletePhase(currentPhase, in: context)
            }
        }
        
        self.currentPhase = nil
        self.currentSegment = nil
        
        return showSavingAlert
    }
    
    func finishCurrentSegment(with oldType: WorkType?, creatingNewSegment: Bool, context: ModelContext?, currentPhaseState: TimerPhase, workType: WorkType?) {
        
        guard currentPhaseState == .work else { return }
        guard let currentSegment = currentSegment else { return }
        guard let phase = currentPhase else { return }
        guard let context = context else { return }
        
        let duration = Date().timeIntervalSince(currentSegment.startTime)
        
        if duration >= minimumSessionDuration {
            currentSegment.endTime = Date()
            currentSegment.phase = phase
            currentSegment.workType = oldType
        } else {
            if let index = phase.segments?.firstIndex(where: { $0.id == currentSegment.id }) {
                phase.segments?.remove(at: index)
            }
            dataSource.deleteWorkSegment(currentSegment, in: context)
        }
        
        workType?.lastUsedAt = Date()
        
        if creatingNewSegment {
            
            let segment = WorkSegment(startTime: Date())
            
            if phase.segments == nil {
                phase.segments = [segment]
            } else {
                phase.segments?.append(segment)
            }
            
            dataSource.addWorkSegment(segment, in: context)
            
            self.currentSegment = segment
        }
        // context is saved on the addWorkSegment method
    }
    
    func setInterruptedPhase() {
        guard let phase = currentPhase else { return }
        guard phase.phaseType == .work else { return }
        
        phase.interrupted = true
    }
    
    enum DataModel {
        case phase, segment
    }
    
    // MARK: - Définir les UUID à restaurer
    func setPendingRestore(phaseUUID: String?, segmentUUID: String?) {
        
        if let stringuuid = phaseUUID, let uuid = UUID(uuidString: stringuuid) {
            pendingPhaseUUID = uuid
            tryRestorePhase()
        }
        
        if let stringuuid = segmentUUID, let uuid = UUID(uuidString: stringuuid) {
            pendingSegmentUUID = uuid
            tryRestoreSegment()
        }
    }
    
    // MARK: - Observer les sauvegardes du contexte
    func observeContextChanges() {
        let context = SwiftDataService.sharedContainer.mainContext
        
        contextObserver = NotificationCenter.default
            .publisher(for: ModelContext.didSave, object: context)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.tryRestorePhase()
                self?.tryRestoreSegment()
            }
    }
    
    // MARK: - Restaurer Phase
    func tryRestorePhase() {
        guard let uuid = pendingPhaseUUID else { return }
        let context = SwiftDataService.sharedContainer.mainContext
        let descriptor = FetchDescriptor<Phase>(
            predicate: #Predicate { $0.endTime == nil },
            sortBy: [SortDescriptor(\.startTime, order: .reverse)]
        )
        
        do {
            if let phase = try context.fetch(descriptor).first {
                
                if phase.phaseID == uuid {
                     self.currentPhase = phase
                     self.pendingPhaseUUID = nil
                 }
            }
        } catch {
            Logger.database.error("Production Error: \(error.localizedDescription)")
            
            self.pendingPhaseUUID = nil
        }
    }
    
    // MARK: - Restaurer WorkSegment
    func tryRestoreSegment() {
        guard let uuid = pendingSegmentUUID else { return }
        let context = SwiftDataService.sharedContainer.mainContext
        let descriptor = FetchDescriptor<WorkSegment>(
            predicate: #Predicate { $0.segmentID == uuid }
        )
        
        do {
            if let segment = try context.fetch(descriptor).first {
                self.currentSegment = segment
                self.pendingSegmentUUID = nil
            }
        } catch {
            Logger.database.error("Production Error: \(error.localizedDescription)")
            
            self.pendingSegmentUUID = nil
        }
    }
}

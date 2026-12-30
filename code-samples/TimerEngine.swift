import Foundation

struct TimerEngine {
    private(set) var elapsed: Int = 0
    
    private(set) var startDate: Date?
    private(set) var pausedDate: Date?
    private(set) var accumulatedPause: TimeInterval = 0
    
    var isRunning: Bool {
        return startDate != nil && pausedDate == nil
    }
    
    mutating func tick(at date: Date = Date()) {
        guard let startDate else { return }

        let pausedTime = accumulatedPause
        let activeDuration = date.timeIntervalSince(startDate) - pausedTime

        elapsed = max(0, Int(activeDuration))
    }
    
    mutating func start(at date: Date = Date()) {
        if let pausedDate = pausedDate {
            // restart
            accumulatedPause += date.timeIntervalSince(pausedDate)
            self.pausedDate = nil
        } else if startDate == nil {
            // fresh start
            elapsed = 0
            accumulatedPause = 0
            startDate = date
        }
    }
    
    mutating func stop(at date: Date = Date()) {
        guard isRunning else { return }
        pausedDate = date
    }
    
    mutating func reset() {
        elapsed = 0
        startDate = nil
        pausedDate = nil
        accumulatedPause = 0
    }
    
    mutating func restore(elapsed: Int) {
        self.elapsed = elapsed
        // On initialise le startDate dans le passé pour simuler la progression
        self.startDate = Date().addingTimeInterval(-TimeInterval(elapsed))
        // On le met immédiatement en pause car l'app vient de redémarrer
        self.pausedDate = Date()
        self.accumulatedPause = 0
    }
    
    mutating func updateEngine(startDate: Date?, pausedDate: Date?, accumulatedPause: TimeInterval, elapsed: Int) {
        self.startDate = startDate
        self.pausedDate = pausedDate
        self.accumulatedPause = accumulatedPause
        self.elapsed = elapsed
    }
}

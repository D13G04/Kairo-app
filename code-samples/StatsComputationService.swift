import Foundation
import SwiftUI
import SwiftData

actor StatsComputationService {
    private let container: ModelContainer
    private let calendar: Calendar
    private let isoCalendar: Calendar
    
    init(container: ModelContainer) {
        self.container = container
        var cal = Calendar.current
        cal.locale = .autoupdatingCurrent
        self.calendar = cal
        
        var iso = Calendar(identifier: .iso8601)
        iso.locale = .autoupdatingCurrent
        self.isoCalendar = iso
    }
    
    // MARK: - Generic Fetch Helpers
    private func fetchPhases(in range: (start: Date, end: Date)) throws -> [PhaseSnapshot] {
        let context = ModelContext(container)
        let start = range.start
        let end = range.end
        let descriptor = FetchDescriptor<Phase>(
            predicate: #Predicate<Phase> { $0.startTime >= start && $0.startTime < end && $0.endTime != nil}
        )
        return try context.fetch(descriptor).map { PhaseSnapshot(from: $0) }
    }
    
    private func fetchSegments(in range: (start: Date, end: Date)) throws -> [WorkSegmentSnapshot] {
        let context = ModelContext(container)
        let start = range.start
        let end = range.end
        let descriptor = FetchDescriptor<WorkSegment>(
            predicate: #Predicate<WorkSegment> { $0.startTime >= start && $0.startTime < end && $0.endTime != nil}
        )
        return try context.fetch(descriptor).map { WorkSegmentSnapshot(from: $0) }
    }

    // MARK: - Public Compute Methods
    
    func computeDayStats(date: Date) async -> DayStats {
        let startOfPrevDay = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: date))!
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))!
        
        do {
            let phases = try fetchPhases(in: (startOfPrevDay, endOfDay))
            let segments = try fetchSegments(in: (startOfPrevDay, endOfDay))
            return performDayCalculations(phases: phases, segments: segments, date: date)
        } catch {
            return DayStats(phasesOfDay: [], workSegmentsOfDay: [])
        }
    }

    func computeWeekStats(date: Date) async -> WeekStats {
        let range = weekAndPrevRange(for: date)
        do {
            let phases = try fetchPhases(in: range)
            let segments = try fetchSegments(in: range)
            return performWeekCalculations(phases: phases, segments: segments, date: date)
        } catch {
            return WeekStats(phasesOfWeek: [], workSegmentsOfWeek: [])
        }
    }

    func computeMonthStats(date: Date) async -> MonthStats {
        let range = monthAndPrevRange(for: date)
        do {
            let phases = try fetchPhases(in: range)
            let segments = try fetchSegments(in: range)
            return performMonthCalculations(phases: phases, segments: segments, date: date)
        } catch {
            return MonthStats(phasesOfMonth: [], workSegmentsOfMonth: [])
        }
    }

    // MARK: - Calculation Engines (Private)

    private func performDayCalculations(phases: [PhaseSnapshot], segments: [WorkSegmentSnapshot], date: Date) -> DayStats {
        let phasesOfDay = phases.filter { calendar.isDate($0.startTime, inSameDayAs: date) }
            .sorted { $0.startTime < $1.startTime }
        let segmentsOfDay = segments.filter { calendar.isDate($0.startTime, inSameDayAs: date) }
        
        let prevDate = calendar.date(byAdding: .day, value: -1, to: date)!
        let phasesPrev = phases.filter { calendar.isDate($0.startTime, inSameDayAs: prevDate) }
            .sorted { $0.startTime < $1.startTime }
        
        let cycles = completedCycles(for: phasesOfDay)
        let workDur = totalDuration(of: .work, for: phasesOfDay)
        let workInter = workInterruptions(for: phasesOfDay)
        let avgWorkDuration = averageWorkDuration(for: phasesOfDay)
        
        let workDurPrev = totalDuration(of: .work, for: phasesPrev)
        let avgWorkDurationPrev = averageWorkDuration(for: phasesPrev)

        return DayStats(
            phasesOfDay: phasesOfDay,
            workSegmentsOfDay: segmentsOfDay,
            completedCyclesDay: cycles,
            trendCompletedCyclesDay: calculateTrend(current: cycles, previous: completedCycles(for: phasesPrev)),
            totalDayWorkDuration: workDur,
            trendTotalDayWorkDuration: calculateTrend(current: workDur, previous: workDurPrev),
            workInterruptionsDay: workInter,
            trendWorkInterruptionsDay: calculateTrend(current: workInter, previous: workInterruptions(for: phasesPrev)),
            averageWorkDurationDay: avgWorkDuration,
            trendAverageWorkDurationDay: calculateTrend(current: avgWorkDuration, previous: avgWorkDurationPrev),
            phaseDurationsDay: phaseDurations(on: date, for: phasesOfDay),
            workTypeDurationsDay: workTypeDurations(on: date, for: segmentsOfDay),
            endOfLastSession: phasesOfDay.last(where: { $0.phaseType == .work })?.endTime
        )
    }

    private func performWeekCalculations(phases: [PhaseSnapshot], segments: [WorkSegmentSnapshot], date: Date) -> WeekStats {
        // Data
        let currentWeek = weekRange(for: date)

        let phasesOfWeek = phases
            .filter { $0.startTime >= currentWeek.start && $0.startTime < currentWeek.end }
            .sorted { $0.startTime < $1.startTime }

        let segmentsOfWeek = segments
            .filter { $0.startTime >= currentWeek.start && $0.startTime < currentWeek.end }
        
        let prevWeekDate = calendar.date(byAdding: .day, value: -7, to: currentWeek.start)!
        let prevWeek = weekRange(for: prevWeekDate)

        let phasesPrevWeek = phases
            .filter { $0.startTime >= prevWeek.start && $0.startTime < prevWeek.end }
            .sorted { $0.startTime < $1.startTime }
        
        // Computing
        let totalWork = totalDuration(of: .work, for: phasesOfWeek)
        let prevTotalWork = totalDuration(of: .work, for: phasesPrevWeek)
        
        let days = groupPhasesByDay(phasesOfWeek)
        let prevDays = groupPhasesByDay(phasesPrevWeek)
        
        let cyclesWeek = days.values.reduce(0) { $0 + completedCycles(for: $1) }
        let cyclesPrevWeek = prevDays.values.reduce(0) { $0 + completedCycles(for: $1) }
        
        let interruptionsWeek = days.values.reduce(0) { $0 + workInterruptions(for: $1) }
        let interruptionsPrevWeek = prevDays.values.reduce(0) { $0 + workInterruptions(for: $1) }
        
        let avgWorkDurationWeek = avgWorkDurationInWorkingDays(total: totalWork, workDays: nbrOfWorkingDays(from: phasesOfWeek))
        let avgWorkDurationPrevWeek = avgWorkDurationInWorkingDays(total: prevTotalWork, workDays: nbrOfWorkingDays(from: phasesPrevWeek))
        
        return WeekStats(
            phasesOfWeek: phasesOfWeek,
            workSegmentsOfWeek: segmentsOfWeek,
            
            totalWorkDurationWeek: totalWork,
            trendTotalWorkDurationWeek: calculateTrend(current: totalWork, previous: prevTotalWork),
            
            totalBreakDurationWeek: totalDuration(of: .shortBreak, for: phasesOfWeek) + totalDuration(of: .longBreak, for: phasesOfWeek),
            
            completedCyclesWeek: cyclesWeek,
            trendCompletedCyclesWeek: calculateTrend(current: cyclesWeek, previous: cyclesPrevWeek),
            
            workInterruptionsWeek: interruptionsWeek,
            trendWorkInterruptionsWeek: calculateTrend(current: interruptionsWeek, previous: interruptionsPrevWeek),
            
            averageWorkDurationWeek: avgWorkDurationWeek,
            trendAverageWorkDurationWeek: calculateTrend(current: avgWorkDurationWeek, previous: avgWorkDurationPrevWeek),
            
            workPerDayAndTypeInWeek: workPerPeriodAndType(segments: segmentsOfWeek, period: .week, date: date)
        )
    }

    private func performMonthCalculations(phases: [PhaseSnapshot], segments: [WorkSegmentSnapshot], date: Date) -> MonthStats {
        // Data
        let currentMonth = monthRange(for: date)

        let phasesOfMonth = phases
            .filter { $0.startTime >= currentMonth.start && $0.startTime < currentMonth.end }
            .sorted { $0.startTime < $1.startTime }

        let segmentsOfMonth = segments
            .filter { $0.startTime >= currentMonth.start && $0.startTime < currentMonth.end }
        
        let prevMonthDate = calendar.date(byAdding: .month, value: -1, to: date)!
        let prevMonth = monthRange(for: prevMonthDate)

        let phasesPrevMonth = phases
            .filter { $0.startTime >= prevMonth.start && $0.startTime < prevMonth.end }
            .sorted { $0.startTime < $1.startTime }
        
        // Computing
        let totalWorkMonth = totalDuration(of: .work, for: phasesOfMonth)
        let totalWorkPrevMonth = totalDuration(of: .work, for: phasesPrevMonth)
        
        let nbrDaysMonth = calendar.range(of: .day, in: .month, for: date)?.count ?? 30
        
        let cyclesMonth = groupPhasesByDay(phasesOfMonth).values.reduce(0) { $0 + completedCycles(for: $1) }
        let cyclesPrevMonth = groupPhasesByDay(phasesPrevMonth).values.reduce(0) { $0 + completedCycles(for: $1) }
        
        let workInterruptionsMonth = groupPhasesByDay(phasesOfMonth).values.reduce(0) { $0 + workInterruptions(for: $1) }
        let workInterruptionsPrevMonth = groupPhasesByDay(phasesPrevMonth).values.reduce(0) { $0 + workInterruptions(for: $1) }
        
        let avgWorkMonth = avgWorkDurationInWorkingDays(total: totalWorkMonth, workDays: nbrOfWorkingDays(from: phasesOfMonth))
        let avgWorkPrevMonth = avgWorkDurationInWorkingDays(total: totalWorkPrevMonth, workDays: nbrOfWorkingDays(from: phasesPrevMonth))

        return MonthStats(
            phasesOfMonth: phasesOfMonth,
            workSegmentsOfMonth: segmentsOfMonth,
            nbrOfDaysInMonth: nbrDaysMonth,
            totalWorkDurationMonth: totalWorkMonth,
            trendTotalWorkDurationMonth: calculateTrend(current: totalWorkMonth, previous: totalWorkPrevMonth),
            totalBreakDurationMonth: totalDuration(of: .shortBreak, for: phasesOfMonth) + totalDuration(of: .longBreak, for: phasesOfMonth),
            completedCyclesMonth: cyclesMonth,
            trendCompletedCyclesMonth: calculateTrend(current: cyclesMonth, previous: cyclesPrevMonth),
            workInterruptionsMonth: workInterruptionsMonth,
            trendWorkInterruptionsMonth: calculateTrend(current: workInterruptionsMonth, previous: workInterruptionsPrevMonth),
            averageWorkDurationMonth: avgWorkMonth,
            trendAverageWorkDurationMonth:  calculateTrend(current: avgWorkMonth, previous: avgWorkPrevMonth),
            workPerDayAndTypeInMonth: workPerPeriodAndType(segments: segmentsOfMonth, period: .month, date: date)
        )
    }

    // MARK: - Core Logic Helpers

    private func totalDuration(of type: TimerPhase, for phases: [PhaseSnapshot]) -> Int {
        phases.filter { $0.phaseType == type }.reduce(0) { $0 + $1.duration }
    }

    private func completedCycles(for phases: [PhaseSnapshot]) -> Int {
        phases.filter { $0.phaseType == .work }.count
    }

    private func averageWorkDuration(for phases: [PhaseSnapshot]) -> Int {
        let workPhases = phases.filter { $0.phaseType == .work }
        guard !workPhases.isEmpty else { return 0 }
        return workPhases.reduce(0) { $0 + $1.duration } / workPhases.count
    }
    
    private func avgWorkDurationInWorkingDays(total: Int, workDays: Int) -> Int {
        guard workDays > 0 else { return 0 }
        return total / workDays
    }
    
    private func nbrOfWorkingDays(from phases: [PhaseSnapshot]) -> Int {
        let workPhases = phases.filter({ $0.phaseType == .work })
        
        let workDays = Set(workPhases.map{calendar.startOfDay(for: $0.startTime)})
        
        return workDays.count
    }

    private func workInterruptions(for phases: [PhaseSnapshot]) -> Int {
        let workPhases = phases.filter({ $0.phaseType == .work })
        
        let total = workPhases.reduce(0) {total, value in
            total + (value.interrupted ? 1 : 0)
        }
        
        return total
    }

    private func workPerPeriodAndType(segments: [WorkSegmentSnapshot], period: StatsViewModel.TimePeriod, date: Date) -> [WorkEntry] {
        let component: Calendar.Component = (period == .week) ? .weekday : .day
        let groupedByDay = Dictionary(grouping: segments) { isoCalendar.component(component, from: $0.startTime) }
        
        let range = (period == .week) ? [2,3,4,5,6,7,1] : Array(1...(calendar.range(of: .day, in: .month, for: date)?.count ?? 31))
        let symbols = isoCalendar.shortWeekdaySymbols
        
        return range.flatMap { dayUnit -> [WorkEntry] in
            let label = (period == .week) ? symbols[dayUnit - 1] : "\(dayUnit)"
            let daySegments = groupedByDay[dayUnit] ?? []
            
            if daySegments.isEmpty {
                return [WorkEntry(id: "\(period)-\(dayUnit)-empty", day: label, type: "nil", duration: 0, color: .gray)]
            }
            
            let byType = Dictionary(grouping: daySegments) { $0.workTypeName ?? "Autre" }
            return byType.map { (type, segs) in
                WorkEntry(
                    id: "\(period)-\(dayUnit)-\(normalizeKey(type))",
                    day: label,
                    type: type,
                    duration: segs.reduce(0) { $0 + $1.duration },
                    color: segs.first?.workTypeColor ?? .gray
                )
            }
        }
    }

    // MARK: - Shared Utils
    private func groupPhasesByDay(_ phases: [PhaseSnapshot]) -> [Date: [PhaseSnapshot]] {
        Dictionary(grouping: phases) { calendar.startOfDay(for: $0.startTime) }
    }

    private func calculateTrend(current: Int, previous: Int, inPercent: Bool = false) -> Int {
        if !inPercent { return current - previous }
        guard previous > 0 else {
            if current == 0 { return 0 }
            else { return 100 }
            }
        return Int(((Double(current - previous) / Double(previous)) * 100).rounded())
    }

    private func weekRange(for date: Date) -> (start: Date, end: Date) {
        let start = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date))!
        let end = calendar.date(byAdding: .day, value: 7, to: start)!
        return (start, end)
    }
    
    private func weekAndPrevRange(for date: Date) -> (start: Date, end: Date) {
        let currentWeek = self.weekRange(for: date)
        let start = calendar.date(byAdding: .day, value: -7, to: currentWeek.start)!
        let end = currentWeek.end
        return (start, end)
    }
    
    private func monthRange(for date: Date) -> (start: Date, end: Date) {
        let start = calendar.date(from: calendar.dateComponents([.year, .month], from: date))!
        let end = calendar.date(byAdding: .month, value: 1, to: start)!
        return (start, end)
    }

    private func monthAndPrevRange(for date: Date) -> (start: Date, end: Date) {
        let currentMonthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: date))!
        let start = calendar.date(byAdding: .month, value: -1, to: currentMonthStart)!
        let end = calendar.date(byAdding: .month, value: 1, to: currentMonthStart)!
        return (start, end)
    }

    private func normalizeKey(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: " ", with: "_")
    }

    private func phaseDurations(on date: Date, for phases: [PhaseSnapshot]) -> [PhaseSegment] {
        let work = totalDuration(of: .work, for: phases)
        let breaks = totalDuration(of: .shortBreak, for: phases) + totalDuration(of: .longBreak, for: phases)
        return [
            PhaseSegment(id: "break-\(dayKey(date))", label: "Break", value: breaks, color: .red),
            PhaseSegment(id: "work-\(dayKey(date))", label: "Work", value: work, color: .green)
        ].filter { $0.value > 0 }.sorted { $0.value > $1.value }
    }

    private func workTypeDurations(on date: Date, for segments: [WorkSegmentSnapshot]) -> [PhaseSegment] {
        let grouped = Dictionary(grouping: segments) { $0.workTypeName ?? "Autre" }
        return grouped.map { (name, segs) in
            PhaseSegment(
                id: "type-\(normalizeKey(name))-\(dayKey(date))",
                label: name,
                value: segs.reduce(0) { $0 + $1.duration },
                color: segs.first?.workTypeColor ?? .gray
            )
        }.sorted { $0.value > $1.value }
    }

    private func dayKey(_ date: Date) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(comps.year ?? 0)\(comps.month ?? 0)\(comps.day ?? 0)"
    }
}

struct MonthStats: Equatable {
    var phasesOfMonth: [PhaseSnapshot] = []
    var workSegmentsOfMonth: [WorkSegmentSnapshot] = []
    
    var nbrOfDaysInMonth: Int = 0
    
    var totalWorkDurationMonth: Int = 0
    var trendTotalWorkDurationMonth: Int = 0
    
    var totalBreakDurationMonth: Int = 0
    
    var completedCyclesMonth: Int = 0
    var trendCompletedCyclesMonth: Int = 0
    
    var workInterruptionsMonth: Int = 0
    var trendWorkInterruptionsMonth: Int = 0
    
    var averageWorkDurationMonth: Int = 0
    var trendAverageWorkDurationMonth: Int = 0
    
    var workPerDayAndTypeInMonth: [WorkEntry] = []
}

struct WeekStats: Equatable {
    var phasesOfWeek: [PhaseSnapshot] = []
    var workSegmentsOfWeek: [WorkSegmentSnapshot] = []
    
    var totalWorkDurationWeek: Int = 0
    var trendTotalWorkDurationWeek: Int = 0
    
    var totalBreakDurationWeek: Int = 0
    
    var completedCyclesWeek: Int = 0
    var trendCompletedCyclesWeek: Int = 0
    
    var workInterruptionsWeek: Int = 0
    var trendWorkInterruptionsWeek: Int = 0
    
    var averageWorkDurationWeek: Int = 0
    var trendAverageWorkDurationWeek: Int = 0
    
    var workPerDayAndTypeInWeek: [WorkEntry] = []
}

struct DayStats: Equatable {
    var phasesOfDay: [PhaseSnapshot] = []
    var workSegmentsOfDay: [WorkSegmentSnapshot] = []
    
    var completedCyclesDay: Int = 0
    var trendCompletedCyclesDay: Int = 0
    
    var totalDayWorkDuration: Int = 0
    var trendTotalDayWorkDuration: Int = 0
    
    var workInterruptionsDay: Int = 0
    var trendWorkInterruptionsDay: Int = 0
    
    var averageWorkDurationDay: Int = 0
    var trendAverageWorkDurationDay: Int = 0
    
    var phaseDurationsDay: [PhaseSegment] = []
    var workTypeDurationsDay: [PhaseSegment] = []
    var endOfLastSession: Date? = nil
}

enum DateRange {
    static func month(for date: Date, calendar: Calendar = .current) -> (start: Date, end: Date) {
        // Version propre : start = 1er du mois, end = 1er du mois suivant (exclusive)
        let start = calendar.date(from: calendar.dateComponents([.year, .month], from: date))!
        let end = calendar.date(byAdding: .month, value: 1, to: start)!
        return (start, end)
    }
    
    static func week(for date: Date, calendar: Calendar = .current) -> (start: Date, end: Date) {
        let start = calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date))!
        let end = calendar.date(byAdding: .day, value: 7, to: start)!
        return (start, end)
    }
}

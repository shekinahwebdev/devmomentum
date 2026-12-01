import Foundation

public enum GoalCalendar {
    public static func isActiveToday(_ goal: EngineeringGoal, today: DateKey) -> Bool {
        if goal.start > today { return false }
        if let end = goal.end, end < today { return false }
        return true
    }
}
public enum Streak {
    /// Consecutive days ending today, or yesterday if today's puzzle is still to be done.
    public static func length(days: Set<Int>, today: Int) -> Int {
        var day = days.contains(today) ? today : today - 1
        var length = 0
        while days.contains(day) {
            length += 1
            day -= 1
        }
        return length
    }
}

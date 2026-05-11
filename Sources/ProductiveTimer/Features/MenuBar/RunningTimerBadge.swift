import SwiftUI

struct RunningTimerBadge: View {
    let entry: TimeEntry
    let runningStartedAt: Date?

    var body: some View {
        if let started = runningStartedAt {
            TimelineView(.periodic(from: started, by: 1)) { context in
                let live = context.date.timeIntervalSince(started)
                let totalSeconds = TimeInterval(entry.minutes * 60) + live
                Text(DurationFormatter.clock(totalSeconds))
                    .font(.callout.monospacedDigit())
                    .foregroundStyle(.red)
            }
        } else {
            Text(DurationFormatter.compact(minutes: entry.minutes))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

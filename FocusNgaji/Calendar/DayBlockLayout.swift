//
//  DayBlockLayout.swift
//  FocusNgaji
//
//  Lane layout for one day column of the weekly timeline (#17,
//  DECISIONS.md T-05; ARCHITECTURE.md §4).
//
//  Blocks inside a day may overlap (two short sessions started around the
//  same time, or a long one with another inside it). The columns are only
//  ~40 pt wide, so overlapping blocks split the column into equal lanes
//  instead of being drawn on top of each other. Pure geometry: no SwiftUI,
//  so the layout is unit-tested directly.
//

import Foundation

/// A day block with its lane inside the day column and its position as a
/// fraction of the day (0 = start of the day, 1 = end of the day).
struct PositionedDayBlock: Identifiable, Equatable, Sendable {
    let block: DayBlock
    /// Zero-based lane inside the overlap cluster.
    let laneIndex: Int
    /// Number of lanes the overlap cluster was split into (always ≥ 1).
    let laneCount: Int
    /// Start of the block as a fraction of the day, clamped to `0...1`.
    let startFraction: Double
    /// End of the block as a fraction of the day, clamped to `startFraction...1`.
    let endFraction: Double

    var id: UUID { block.sessionID }
}

enum DayBlockLayout {
    /// Assigns lanes to the blocks of one day.
    ///
    /// - Blocks are visited in a deterministic order: start ascending, then
    ///   longer blocks first, then session id. The result keeps that order.
    /// - An overlap cluster is a run of blocks that transitively overlap. Each
    ///   block takes the first lane whose previous block has already ended, so
    ///   touching blocks (one ends exactly when the next begins) do not share
    ///   a cluster and reuse lane 0.
    /// - Every block in a cluster gets the cluster's total lane count, so
    ///   columns inside one cluster align without blocks jumping width.
    /// - Zero-length blocks are kept: they get a lane like any other block
    ///   and a zero-height fraction range (the view gives them a minimum
    ///   height so they remain tappable).
    static func layout(
        blocks: [DayBlock],
        dayStart: Date,
        dayEnd: Date,
        minimumDuration: TimeInterval = 0
    ) -> [PositionedDayBlock] {
        let dayDuration = dayEnd.timeIntervalSince(dayStart)
        guard dayDuration > 0 else { return [] }

        let sorted = blocks.sorted { lhs, rhs in
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            if lhs.end != rhs.end { return lhs.end > rhs.end }
            return lhs.sessionID.uuidString < rhs.sessionID.uuidString
        }

        var positioned: [PositionedDayBlock] = []
        positioned.reserveCapacity(sorted.count)
        var cluster: [(block: DayBlock, laneIndex: Int)] = []
        var laneEnds: [Date] = []
        var clusterEnd: Date?

        func flushCluster() {
            guard !cluster.isEmpty else { return }
            let laneCount = max(1, laneEnds.count)
            for item in cluster {
                let startFraction = fraction(of: item.block.start, dayStart: dayStart, duration: dayDuration)
                let rawEnd = fraction(of: item.block.end, dayStart: dayStart, duration: dayDuration)
                positioned.append(
                    PositionedDayBlock(
                        block: item.block,
                        laneIndex: item.laneIndex,
                        laneCount: laneCount,
                        startFraction: startFraction,
                        endFraction: max(startFraction, rawEnd)
                    )
                )
            }
            cluster.removeAll(keepingCapacity: true)
            laneEnds.removeAll(keepingCapacity: true)
            clusterEnd = nil
        }

        for block in sorted {
            // Short blocks are drawn at a minimum height, so they also occupy
            // their lane for at least that long.
            let occupiedEnd = max(block.end, block.start.addingTimeInterval(minimumDuration))

            if let end = clusterEnd, block.start >= end {
                flushCluster()
            }

            let laneIndex: Int
            if let available = laneEnds.firstIndex(where: { $0 <= block.start }) {
                laneIndex = available
                laneEnds[available] = occupiedEnd
            } else {
                laneIndex = laneEnds.count
                laneEnds.append(occupiedEnd)
            }

            cluster.append((block: block, laneIndex: laneIndex))
            clusterEnd = max(clusterEnd ?? occupiedEnd, occupiedEnd)
        }
        flushCluster()

        return positioned
    }

    private static func fraction(of date: Date, dayStart: Date, duration: TimeInterval) -> Double {
        let raw = date.timeIntervalSince(dayStart) / duration
        return min(max(raw, 0), 1)
    }
}

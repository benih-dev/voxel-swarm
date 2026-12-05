import Foundation

/// Uniform 2D hash grid on the XZ plane, rebuilt every frame with a counting
/// sort into flat arrays (no per-frame allocations).
struct SpatialHashGrid {
    let cellSize: Float
    let minCoord: Float
    let columns: Int

    private(set) var cellStart: [Int32]
    private var cursor: [Int32]
    private(set) var items: [Int32]
    private var itemCell: [Int32]

    init(halfExtent: Float, cellSize: Float = 2.0, capacity: Int) {
        self.cellSize = cellSize
        self.minCoord = -halfExtent
        self.columns = max(1, Int((2 * halfExtent / cellSize).rounded(.up)))
        let cells = columns * columns
        cellStart = Array(repeating: 0, count: cells + 1)
        cursor = Array(repeating: 0, count: cells + 1)
        items = Array(repeating: 0, count: capacity)
        itemCell = Array(repeating: -1, count: capacity)
    }

    @inline(__always)
    func cellCoord(_ v: Float) -> Int {
        let c = Int((v - minCoord) / cellSize)
        return min(max(c, 0), columns - 1)
    }

    /// `positionOf` returns nil for inactive items.
    mutating func rebuild(itemCount: Int, positionOf: (Int) -> Vec2?) {
        let n = min(itemCount, itemCell.count)
        for i in 0..<cellStart.count { cellStart[i] = 0 }
        for i in 0..<n {
            if let p = positionOf(i) {
                let c = cellCoord(p.y) * columns + cellCoord(p.x)
                itemCell[i] = Int32(c)
                cellStart[c + 1] += 1
            } else {
                itemCell[i] = -1
            }
        }
        for c in 1..<cellStart.count { cellStart[c] += cellStart[c - 1] }
        for c in 0..<cellStart.count { cursor[c] = cellStart[c] }
        for i in 0..<n {
            let c = Int(itemCell[i])
            guard c >= 0 else { continue }
            items[Int(cursor[c])] = Int32(i)
            cursor[c] += 1
        }
    }

    /// Visits every item in cells overlapping the square around `center`.
    /// Callers still do the exact distance test.
    func forEachCandidate(near center: Vec2, radius: Float, _ body: (Int) -> Void) {
        let x0 = cellCoord(center.x - radius), x1 = cellCoord(center.x + radius)
        let z0 = cellCoord(center.y - radius), z1 = cellCoord(center.y + radius)
        for cz in z0...z1 {
            let row = cz * columns
            for cx in x0...x1 {
                let c = row + cx
                var k = Int(cellStart[c])
                let end = Int(cellStart[c + 1])
                while k < end {
                    body(Int(items[k]))
                    k += 1
                }
            }
        }
    }
}

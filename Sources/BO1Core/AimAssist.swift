import Foundation

/// Selects a target inside a forward aiming cone, preferring alignment over distance.
public enum AimAssist {
    public static func bestTargetIndex(
        origin: Vector3,
        forward: Vector3,
        targets: [Vector3],
        maximumRange: Float = 25,
        minimumAlignment: Float = 0.90
    ) -> Int? {
        guard origin.x.isFinite, origin.y.isFinite, origin.z.isFinite,
              forward.x.isFinite, forward.y.isFinite, forward.z.isFinite,
              maximumRange.isFinite, maximumRange > 0,
              minimumAlignment.isFinite else { return nil }

        let direction = Vector3(x: forward.x, y: 0, z: forward.z).normalized()
        guard direction.lengthSquared > 0 else { return nil }
        let threshold = min(max(minimumAlignment, -1), 1)

        var best: (index: Int, alignment: Float, range: Float)?
        for (index, target) in targets.enumerated() {
            guard target.x.isFinite, target.y.isFinite, target.z.isFinite else { continue }
            let offset = Vector3(x: target.x - origin.x, y: 0, z: target.z - origin.z)
            let range = offset.length
            guard range > 0.001, range <= maximumRange else { continue }
            let alignment = direction.dot(offset / range)
            guard alignment >= threshold else { continue }

            if let current = best {
                if alignment > current.alignment + 0.0001
                    || (abs(alignment - current.alignment) <= 0.0001 && range < current.range) {
                    best = (index, alignment, range)
                }
            } else {
                best = (index, alignment, range)
            }
        }
        return best?.index
    }
}

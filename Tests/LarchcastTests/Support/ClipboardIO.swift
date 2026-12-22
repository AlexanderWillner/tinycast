import Foundation

@testable import Larchcast

func derivativeQueueDrained() async {
    await withCheckedContinuation { continuation in
        ImageDerivative.queue.async { continuation.resume() }
    }
}

import Foundation
import Testing
@testable import PuzzleBoxCore

struct TrialTests {
    private func run(_ bike: inout TrialBike, _ track: Track, seconds: Double, _ input: TrialInput, _ ultras: UltraSet = .off) {
        let frames = Int(seconds * 60)
        for _ in 0..<frames {
            if bike.crashed || bike.finished { break }
            bike.stepFrame(input: input, track: track, ultras: ultras)
        }
    }

    @Test func aBikeRestsOnFlatGround() {
        let track = Track.flat()
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        run(&bike, track, seconds: 3, .idle)
        #expect(!bike.crashed)
        #expect(abs(bike.vy) < 0.25)
        #expect(abs(bike.y - 0.76) < 0.12)
    }

    @Test func aGentleSlopeHoldsWithoutThrottle() {
        let track = Track.slope(degrees: 10)
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track, x: 10)
        let start = bike.x
        run(&bike, track, seconds: 2, .idle)
        #expect(!bike.crashed)
        #expect(abs(bike.x - start) < 0.8)
    }

    @Test func aSteepSlopeSlides() {
        let track = Track.slope(degrees: 48)
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track, x: 10)
        let start = bike.x
        run(&bike, track, seconds: 1.5, .idle)
        #expect(bike.x < start - 0.4)
    }

    @Test func throttleMovesTheBikeForward() {
        let track = Track.flat()
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        run(&bike, track, seconds: 1.5, TrialInput(throttle: 1, brake: 0, lean: 0))
        #expect(bike.x > 4.5)
    }

    @Test func aPowerfulMotorGoesFurther() {
        let track = Track.flat()
        var plain = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        var powered = plain
        let gas = TrialInput(throttle: 1, brake: 0, lean: 0)
        run(&plain, track, seconds: 1.2, gas)
        run(&powered, track, seconds: 1.2, gas, UltraSet(powerMotor: true))
        #expect(powered.x > plain.x + 0.4)
    }

    @Test func aShortWheelieDoesNotCrash() {
        let track = Track.flat()
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        var lifted = false
        for _ in 0..<Int(0.45 * 60) {
            bike.stepFrame(input: TrialInput(throttle: 1, brake: 0, lean: -1), track: track, ultras: .off)
            if bike.frontPen <= 0.001 { lifted = true }
            if bike.crashed { break }
        }
        #expect(lifted)
        #expect(!bike.crashed)
    }

    @Test func airLeanChangesTheSpin() {
        let track = Track.flat()
        func spin(_ lean: Double) -> Double {
            var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
            bike.y += 4
            for _ in 0..<20 {
                bike.stepFrame(input: TrialInput(throttle: 0, brake: 0, lean: lean), track: track, ultras: .off)
            }
            return bike.omega
        }
        #expect(spin(1) * spin(-1) < 0)
    }

    @Test func aHeadHitEndsTheRunAndImmortalityDoesNot() {
        let track = Track.flat()
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        bike.y = -0.2
        bike.stepFrame(input: .idle, track: track, ultras: .off)
        #expect(bike.crashed)
        var immortal = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        immortal.y = -0.2
        immortal.stepFrame(input: .idle, track: track, ultras: UltraSet(immortal: true))
        #expect(!immortal.crashed)
    }

    @Test func aSmallDropLandsOnBothWheels() {
        let track = Track.flat()
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        bike.y += 0.35
        run(&bike, track, seconds: 2, .idle)
        #expect(!bike.crashed)
        #expect(bike.rearPen > 0)
    }

    @Test func theMoonFallsSlowerThanEarth() {
        let track = Track.flat()
        func speed(_ world: WorldKind, _ ultras: UltraSet = .off) -> Double {
            var bike = TrialBike.spawned(vehicle: .trial, world: world, track: track)
            bike.y += 3
            run(&bike, track, seconds: 0.35, .idle, ultras)
            return bike.vy
        }
        #expect(speed(.moon) > speed(.earth))
        #expect(speed(.earth, UltraSet(moonGravity: true)) > speed(.earth) + 0.5)
    }

    @Test func iceSlidesWhereEarthHolds() {
        let track = Track.slope(degrees: 12)
        var earth = TrialBike.spawned(vehicle: .trial, world: .earth, track: track, x: 10)
        let earthStart = earth.x
        run(&earth, track, seconds: 1.5, .idle)
        var ice = TrialBike.spawned(vehicle: .trial, world: .ice, track: track, x: 10)
        let iceStart = ice.x
        run(&ice, track, seconds: 1.5, .idle)
        #expect(!earth.crashed)
        #expect(abs(earth.x - earthStart) < 0.8)
        #expect(ice.x < iceStart - 0.3)
    }

    @Test func superGripHoldsASlopeThatSlides() {
        let track = Track.slope(degrees: 48)
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track, x: 10)
        let start = bike.x
        run(&bike, track, seconds: 1.2, .idle, UltraSet(superGrip: true))
        #expect(!bike.crashed)
        #expect(abs(bike.x - start) < 1)
    }

    @Test func slowMotionCoversLessGround() {
        let track = Track.flat()
        let gas = TrialInput(throttle: 1, brake: 0, lean: 0)
        var fast = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        var slow = fast
        run(&fast, track, seconds: 1, gas)
        run(&slow, track, seconds: 1, gas, UltraSet(slowMotion: true))
        #expect(slow.x < fast.x - 0.4)
    }

    @Test func aFastWheelDoesNotFallThroughANarrowPeak() {
        var points: [TrackPoint] = []
        for index in 0..<40 {
            let x = Double(index) * 0.5
            let y = (11.6 < x && x < 12.2) ? 1.4 : 0
            points.append(TrackPoint(x: x, y: y))
        }
        let peak = Track(points: points, finishX: 18)
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: peak)
        bike.x = 8
        bike.y = 0.76
        bike.vx = 22
        bike.advance(input: .idle, track: peak, ultras: .off, dt: 1.0 / 15, depth: 0)
        let buried = bike.y < peak.height(at: bike.x) - 0.05 && bike.x > 11.5 && bike.x < 12.4
        #expect(!buried)
    }

    @Test func aWheelBuriedPastTheContactBandCrashes() {
        let track = Track.flat()
        var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        bike.y = -2
        bike.advance(input: .idle, track: track, ultras: .off, dt: 1.0 / 240, depth: 6)
        #expect(bike.crashed)
        var immortal = bike
        immortal.crashed = false
        var ultras = UltraSet.off
        ultras.immortal = true
        immortal.advance(input: .idle, track: track, ultras: ultras, dt: 1.0 / 240, depth: 6)
        #expect(!immortal.crashed)
    }

    @Test func theSameInputRepeats() {
        let track = Track.flat()
        func end() -> TrialBike {
            var bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
            run(&bike, track, seconds: 0.5, TrialInput(throttle: 0.5, brake: 0.1, lean: -0.2))
            return bike
        }
        #expect(end() == end())
    }

    @Test func pauseDoesNotAdvanceTheBike() {
        let track = Track.flat()
        let bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        #expect(!RideClock.advances(secretOpen: true, paused: false))
        #expect(!RideClock.advances(secretOpen: false, paused: true))
        #expect(RideClock.advances(secretOpen: false, paused: false))
        #expect(bike.x == TrialBike.spawned(vehicle: .trial, world: .earth, track: track).x)
    }

    @Test func ghostsFinishEveryPublishedSeed() {
        let worlds: [WorldKind] = [.earth, .sand, .jungle, .ice, .caldera, .mars, .moon]
        let lessons: [TrackLesson] = [.hills, .table, .mixed]
        for vehicle in VehicleKind.allCases {
            for world in worlds {
                for lesson in lessons {
                    for seed in [UInt64(1), 7] {
                        let published = TrackGenerator.publish(seed: seed, lesson: lesson, vehicle: vehicle, world: world)
                        let again = TrackGenerator.publish(seed: seed, lesson: lesson, vehicle: vehicle, world: world)
                        #expect(published.track == again.track)
                        #expect(GhostRider.finishes(vehicle: vehicle, world: world, track: published.track))
                    }
                }
            }
        }
    }

    @Test func aDifferentSeedChangesTheGround() {
        let first = TrackGenerator.publish(seed: 1, lesson: .hills, vehicle: .trial, world: .earth)
        let second = TrackGenerator.publish(seed: 2, lesson: .hills, vehicle: .trial, world: .earth)
        #expect(first.track.points != second.track.points)
    }

    @Test func hillLessonsStayOnContinuousGround() {
        let track = TrackGenerator.build(seed: 4, lesson: .hills, vehicle: .trial, world: .earth)
        for index in 1..<track.points.count {
            let dx = track.points[index].x - track.points[index - 1].x
            #expect(dx >= 1)
        }
    }

    @Test func aSpikeIsEasedUntilTheGhostFinishes() {
        let published = TrackGenerator.makePassable(Track.spike(), vehicle: .trial, world: .earth)
        #expect(GhostRider.finishes(vehicle: .trial, world: .earth, track: published.track))
    }

    @Test func iceHillsStayInsideTheIcyBudget() {
        let budget = VehicleKind.trial.slopeBudget(in: .ice)
        let track = TrackGenerator.build(seed: 9, lesson: .hills, vehicle: .trial, world: .ice)
        for index in 1..<track.points.count {
            let dx = track.points[index].x - track.points[index - 1].x
            let dy = track.points[index].y - track.points[index - 1].y
            if dx > 0 {
                #expect(abs(dy / dx) <= budget + 0.02)
            }
        }
    }

    @Test func theRecordHoldIsFiveSecondsOnTheTileOnly() {
        let record = TouchRect(x: 280, y: 16, width: 78, height: 44)
        let gas = TouchRect(x: 620, y: 320, width: 88, height: 64)
        #expect(!record.intersects(gas))
        #expect(!RecordHoldRule.opensSecret(duration: 4.9, startX: 300, startY: 30, record: record))
        #expect(RecordHoldRule.opensSecret(duration: 5, startX: 300, startY: 30, record: record))
        #expect(!RecordHoldRule.opensSecret(duration: 8, startX: gas.x + 4, startY: gas.y + 4, record: record))
        #expect(SecretEntry.destination(hasPassword: false) == .messenger)
        #expect(SecretEntry.destination(hasPassword: true) == .lock)
    }

    @Test func forceUltrasDoNotWriteARecordAndTheGhostIgnoresThem() {
        #expect(UltraSet.off.allowsRecord)
        #expect(UltraSet(allPark: true, ghostTrace: true).allowsRecord)
        #expect(!UltraSet(immortal: true).allowsRecord)
        #expect(!UltraSet(moonGravity: true).allowsRecord)
        #expect(!UltraSet(superGrip: true).allowsRecord)
        #expect(!UltraSet(powerMotor: true).allowsRecord)
        #expect(!UltraSet(slowMotion: true).allowsRecord)
        #expect(RecordBook.allowsWrite(.off))
        let fair = TrackGenerator.publish(seed: 5, lesson: .hills, vehicle: .trial, world: .earth)
        #expect(GhostRider.finishes(vehicle: .trial, world: .earth, track: fair.track))
    }

    @Test func theWholeParkDoesNotEraseHonestProgress() {
        var career = Career()
        career = career.clearing("0-0")
        #expect(!career.allows(.quad, ultras: .off))
        #expect(career.allows(.quad, ultras: UltraSet(allPark: true)))
        #expect(career.cleared.contains("0-0"))
        #expect(career.allows(.trial, ultras: .off))
        let league = career.clearing("0-1").clearing("0-2")
        #expect(league.allows(.quad, ultras: .off))
        #expect(!league.allows(.enduro, ultras: .off))
    }

    @Test func drawingDoesNotMoveTheChassis() {
        let track = Track.flat()
        let bike = TrialBike.spawned(vehicle: .trial, world: .earth, track: track)
        let before = bike
        let mark = TrialPicture.mark(of: bike)
        #expect(bike == before)
        #expect(mark.x == bike.x)
        #expect(mark.angle == bike.angle)
    }

    @Test func moonAndEarthRecordsUseDifferentKeys() {
        let moon = RecordBook.key(vehicle: .trial, world: .moon, seed: 4, trackID: "gen")
        let earth = RecordBook.key(vehicle: .trial, world: .earth, seed: 4, trackID: "gen")
        #expect(moon != earth)
    }

    @Test func thePortraitCameraKeepsTheHillAheadAboveTheButtons() {
        let width = 390.0
        let height = 844.0
        let framing = RideCamera(width: width, height: height, airborne: false)
        let bike = framing.project(pointX: 10, pointY: 0.7, cameraX: 10, width: width, height: height)
        let ahead = framing.project(pointX: 16, pointY: 0, cameraX: 10, width: width, height: height)
        #expect(bike.x > 40 && bike.x < width * 0.45)
        #expect(ahead.x > bike.x && ahead.x < width)
        #expect(bike.y < height - 140)
        let air = RideCamera(width: width, height: height, airborne: true)
        #expect(air.scale < framing.scale)
    }
}

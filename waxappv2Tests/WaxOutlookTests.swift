//
//  WaxOutlookTests.swift
//  waxappv2Tests
//

import AppIntents
import Foundation
import Testing

@testable import waxappv2

@MainActor
@Suite("Coming hours, prep plan and Siri")
struct WaxOutlookTests {
  private let start = Date(timeIntervalSince1970: 1_800_000_000)
  private var library: [WaxProduct] { ["swix.V30", "swix.V40", "swix.V45", "swix.V50"].compactMap(WaxCatalog.product(withID:)) }

  private func outlook(_ temperatures: [Int]) -> WaxOutlook {
    WaxOutlook(
      hours: temperatures.enumerated().map { index, temperature in
        OutlookHour(
          date: start.addingTimeInterval(Double(index) * 3600),
          conditions: WaxConditions(temperatureC: temperature, snowType: .fineGrained))
      })
  }

  private func top(_ temperature: Int) -> WaxProduct? {
    WaxRecommender.pick(
      products: library, conditions: WaxConditions(temperatureC: temperature, snowType: .fineGrained)).top?.product
  }

  @Test("Steady weather holds to the last hour")
  func holds() {
    let outlook = outlook(Array(repeating: -8, count: 6))
    #expect(outlook.stretches(products: library).count == 1)
    #expect(outlook.verdict(products: library) == .holds(until: start.addingTimeInterval(5 * 3600)))
  }

  @Test("A lasting change names the next wax and its hour")
  func changes() throws {
    let next = try #require(top(-1))
    #expect(next != top(-12))
    let outlook = outlook([-12, -12, -12, -1, -1, -1])
    #expect(outlook.verdict(products: library) == .changes(to: next, at: start.addingTimeInterval(3 * 3600)))
  }

  @Test("A single odd hour is not worth a new wax")
  func ignoresBlips() {
    let stretches = outlook([-12, -12, -1, -12, -12]).stretches(products: library)
    #expect(stretches.count == 1)
    #expect(stretches.first?.hours == 5)
  }

  @Test("Stretches always add up to every hour")
  func coversEveryHour() {
    let outlook = outlook([-15, -9, -6, -3, -2, -1, -1, -4, -7, -12])
    #expect(outlook.stretches(products: library).reduce(0) { $0 + $1.hours } == outlook.hours.count)
  }

  @Test("Only now is known: nothing is claimed about later")
  func singleHour() {
    #expect(outlook([-5]).verdict(products: library) == nil)
    #expect(WaxOutlook(points: []).isEmpty)
  }

  @Test("Forecast hours follow the weather and stop where it stops")
  func fromPoints() {
    let points: [WeatherDataPointModel] = (-48..<6).map { (hour: Int) -> WeatherDataPointModel in
      let temperature: Double = hour < 0 ? -10 : Double(hour) - 10
      return WeatherDataPointModel(
        start: start.addingTimeInterval(Double(hour) * 3600), end: start.addingTimeInterval(Double(hour + 1) * 3600),
        averageAmountOfSnow: 0, averageAmountOfRain: 0, averageTemperature: temperature,
        relativeHumidity: 0.7, windSpeed: 1, snowDepthCM: 40)
    }
    let outlook = WaxOutlook(points: points, now: start, count: 24)
    #expect(outlook.hours.first?.date == start)
    #expect(outlook.hours.count < 9)
    #expect(outlook.hours.map(\.date) == outlook.hours.map(\.date).sorted())
    let temperatures: [Int] = outlook.hours.map { $0.conditions.temperatureC }
    #expect(temperatures.last! > temperatures.first!)
  }

  @Test("Glide is ironed on before grip, with bases under each")
  func prepOrder() {
    let glide = WaxCatalog.all.filter { $0.domain == .glide }
    let grip = WaxCatalog.all.filter { $0.domain == .grip }
    for (temperature, snow) in [(-8, SnowType.fineGrained), (2, .wetCorn), (-20, .newFallen), (-4, .frozenCorn)] {
      let plan = PrepPlan(
        conditions: WaxConditions(temperatureC: temperature, snowType: snow),
        glideProducts: glide, gripProducts: grip, outlook: nil)
      let order: [PrepStep.Kind] = [.clean, .glideBase, .glide, .gripBase, .grip, .finish]
      let positions = plan.allSteps.compactMap { order.firstIndex(of: $0.kind) }
      #expect(positions == positions.sorted())
      #expect(plan.allSteps.first?.kind == .clean && plan.allSteps.last?.kind == .finish)
      #expect(plan.glide != nil && plan.grip != nil)
      // The everyday job leaves the glide alone and is otherwise the same.
      let everyday = plan.steps(includingGlide: false).map(\.kind)
      #expect(everyday.first == .clean && everyday.last == .finish && everyday.contains(.grip))
      #expect(!everyday.contains(.glide) && !everyday.contains(.glideBase))
      #expect(Set(plan.allSteps.map(\.id)).count == plan.allSteps.count)
    }
  }

  @Test("Siri finds a wax by code, brand and code, or colour", arguments: ["V45", "v 45", "Swix V45"])
  func findsWax(query: String) async throws {
    #expect(try await WaxEntityQuery().entities(matching: query).first?.id == "swix.V45")
  }

  @Test("Times asked for never lie in the past")
  func skiTimes() throws {
    let calendar = Calendar.current
    let evening = try #require(calendar.date(bySettingHour: 20, minute: 0, second: 0, of: start))
    #expect(SkiTime.thisAfternoon.date(now: evening) == evening)
    #expect(SkiTime.tomorrowMorning.date(now: evening) > evening)
    #expect(SkiTime.tomorrowMorning.date(now: evening).timeIntervalSince(evening) < 14 * 3600)
  }
}

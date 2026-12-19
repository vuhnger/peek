import Foundation
import Testing

@testable import PeekCore

struct LaunchAgentPlistTests {
  private func parse(_ data: Data) throws -> [String: Any] {
    try #require(
      try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
  }

  @Test func startsExecutableAtLoad() throws {
    let plist = try parse(LaunchAgentPlist.render(program: "/Apps/Peek.app/Contents/MacOS/Peek"))
    #expect(plist["Label"] as? String == "com.vuhnger.cight")
    #expect(
      plist["ProgramArguments"] as? [String] == [
        "/Apps/Peek.app/Contents/MacOS/Peek", "--launch-agent",
      ])
    #expect(plist["RunAtLoad"] as? Bool == true)
  }

  @Test func restartsOnNonZeroExit() throws {
    let plist = try parse(LaunchAgentPlist.render(program: "/x"))
    let keepAlive = try #require(plist["KeepAlive"] as? [String: Any])
    #expect(keepAlive["SuccessfulExit"] as? Bool == false)
  }

  @Test func readsProgramBack() {
    #expect(
      LaunchAgentPlist.program(in: LaunchAgentPlist.render(program: "/a b/Peek")) == "/a b/Peek")
    #expect(LaunchAgentPlist.program(in: Data("nope".utf8)) == nil)
    #expect(LaunchAgentPlist.program(in: Data()) == nil)
  }
}

struct StartupPlanTests {
  @Test func loneInstanceRuns() {
    #expect(StartupPlan.decide(me: 10, others: [], byLaunchd: false) == .run)
    #expect(StartupPlan.decide(me: 10, others: [], byLaunchd: true) == .run)
  }

  @Test func plainLaunchYieldsToOlder() {
    #expect(StartupPlan.decide(me: 10, others: [4], byLaunchd: false) == .yield)
    #expect(StartupPlan.decide(me: 10, others: [11, 4], byLaunchd: false) == .yield)
  }

  @Test func plainLaunchRunsWhenOldest() {
    #expect(StartupPlan.decide(me: 10, others: [11, 12], byLaunchd: false) == .run)
  }

  @Test func lowestRacerIsOnlySurvivor() {
    let pids: [Int32] = [30, 12, 21, 18, 40, 25]
    let survivors = pids.filter { me in
      StartupPlan.decide(me: me, others: pids.filter { $0 != me }, byLaunchd: false) == .run
    }
    #expect(survivors == [12])
  }

  @Test func launchdWaitsForOtherInstance() {
    #expect(StartupPlan.decide(me: 10, others: [4], byLaunchd: true) == .waitForOthers)
    #expect(StartupPlan.decide(me: 10, others: [11], byLaunchd: true) == .waitForOthers)
  }
}

struct KickstartPlanTests {
  @Test func aPlainLaunchHandsOverToALoadedAgent() {
    #expect(
      StartupPlan.decide(me: 10, others: [], byLaunchd: false, agentLoaded: true) == .kickstart)
    #expect(
      StartupPlan.decide(me: 10, others: [11], byLaunchd: false, agentLoaded: true) == .kickstart)
  }

  @Test func olderInstanceStillBeatsKickstart() {
    #expect(StartupPlan.decide(me: 10, others: [4], byLaunchd: false, agentLoaded: true) == .yield)
  }

  @Test func launchdCopyNeverKicksItself() {
    #expect(StartupPlan.decide(me: 10, others: [], byLaunchd: true, agentLoaded: true) == .run)
  }
}

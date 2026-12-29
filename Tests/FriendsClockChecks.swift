import Foundation

/// Таймер комнаты и украшения: время с сервера любое — не вылетает (аудит r7)
func friendsClockChecks(_ check: (Bool, String) -> Void) {
    check(FriendsClock.minutes(299_001) == "5:00" && FriendsClock.minutes(1) == "0:01" && FriendsClock.minutes(0) == "0:00", "таймер комнаты: 5:00, 0:01, 0:00")
    check(FriendsClock.text(1_800_000) == "30:00" && FriendsClock.text(-5_000) == "00:00", "таймер украшения: 30:00, прошедшее — 00:00")
    check(FriendsClock.minutes(.nan) == "0:00" && FriendsClock.minutes(.infinity) == "0:00" && FriendsClock.text(-.infinity) == "00:00", "таймер: пустое время не роняет")
    check(FriendsClock.text(1e300) == "99:59" && FriendsClock.seconds(Double(Int.max)) == 5999, "таймер: безумно большое время — 99:59, без вылета")
}

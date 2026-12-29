import Foundation

/// р8 (владелец 24.12): в одиночном режиме гирлянда и мишура (обычные и ретро) — без ограничения длины: ведёшь пальцем сколько хочешь.
/// Лампочки идут тем же шагом по всей длине (StrandSpec.bulbs). «С друзьями» — свой расчёт по выданным (FriendsFit), он не меняется
extension StrandSpec {
    static func soloLimit(_ kind: DecorKind) -> Double { .infinity }
}

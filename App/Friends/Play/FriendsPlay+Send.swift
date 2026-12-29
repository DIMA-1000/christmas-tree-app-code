import SwiftUI

/// Отправка повешенного: по одному, по порядку. Нет связи — ждём и пробуем снова, ничего не теряется.
/// Место заняли раньше нас — украшение плавно возвращается в полосу
extension FriendsPlay {
    /// запустить отправку, если есть что слать и экран открыт
    func pump() {
        guard open, sender == nil, decorating, outbox.next != nil else { return }
        run += 1
        let mine = run
        sender = Task { [weak self] in
            await self?.send()
            // остановили и запустили заново — новая отправка своя
            if let self, self.run == mine { self.sender = nil }
        }
    }

    private func send() async {
        var fails: [String: Int] = [:]
        while open, decorating, !Task.isCancelled, let p = outbox.next {
            do {
                try await store.place(p)
                outbox.done(p.uid)
                palette.settled(p.uid)
                keep()
            } catch FriendsError.taken {
                giveBack(p.uid, taken: true)
            } catch FriendsError.spent {
                // 23.12: выданное кончилось — не повторять: украшение возвращается, надпись «закончились», счётчик — по серверу
                giveBack(p.uid, why: L("friends.spent"))
                await store.refresh()
            } catch FriendsError.paid {
                // р6: ретро без признанной сервером покупки. Куплено — сказать серверу и повторить один раз, иначе украшение возвращается
                let n = (fails[p.uid] ?? 0) + 1
                fails[p.uid] = n
                if n < 2, await store.sendBuy() { continue }
                giveBack(p.uid, why: L("tree.locked"))
            } catch FriendsError.offline {
                // связь вернётся — уйдёт само
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            } catch FriendsError.closed {
                // ёлка закрылась или время вышло: решит её состояние
                return
            } catch {
                let n = (fails[p.uid] ?? 0) + 1
                fails[p.uid] = n
                // сервер упорно не принимает — украшение не пропадает, а возвращается в полосу
                if n >= 3 { giveBack(p.uid, taken: false) } else { try? await Task.sleep(nanoseconds: 2_000_000_000) }
            }
        }
    }

    /// украшение — снова в полосе
    private func giveBack(_ uid: String, taken: Bool) {
        giveBack(uid, why: taken ? nil : L("shot.failed"))
    }

    /// why — что сказать; nil — «место занято»
    private func giveBack(_ uid: String, why: String?) {
        if let i = toys.first(where: { $0.id == FriendsScene.id(uid) }) { flyBack(i) }
        // 24.12: половинка пары снова в руке — вторая не теряется, попытка не тратится
        palette.back(uid)
        withAnimation(.easeOut(duration: 0.25)) {
            outbox.remove(uid)
            keep()
            rebuild()
        }
        // свободный выбор: в руке у карточки уже новый uid — выбор не трогаем
        if carrying == nil, hand.contains(where: { $0.uid == uid }) { picked = uid }
        if let why { say(why, for: 2.8) } else { refuse() }
    }

    /// экран закрыт или украшение кончилось: отправка стоит
    func stopSending() {
        sender?.cancel()
        sender = nil
    }
}

#!/bin/sh
# Проверка логики и раскладки без iPhone и без облака: sh tools/check.sh
set -e
cd "$(dirname "$0")/.."
T=$(mktemp -d)
SWIFTC="${SWIFTC:-swiftc}"
# на Linux нет CoreGraphics: CGSize, CGPoint и CGRect даёт Foundation
# раскладка разделена на части (DecorLayout.swift, DecorLayout+Keys.swift, DecorLayout+Near.swift) — берём все
mkdir -p "$T/layout"
for f in App/Layout/*.swift App/Controls/Logic/*.swift; do sed 's/^import CoreGraphics$/import Foundation/' "$f" > "$T/layout/$(basename "$f")"; done
# ёлка с друзьями: только логика без интерфейса (App/Friends/*/Logic) и разбор ответов сервера (FriendsWire — р8, синхрон ёлки)
"$SWIFTC" -swift-version 5 App/Core/*.swift "$T"/layout/*.swift App/Friends/FriendsContract.swift App/Friends/Net/FriendsWire.swift App/Friends/*/Logic/*.swift Tests/*.swift -o "$T/check"
"$T/check" Res/catalog.json

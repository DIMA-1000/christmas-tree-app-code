#!/bin/sh
# Проверка типов всего интерфейса без Mac: вместо библиотек Apple — упрощённые заглушки (tools/typecheck/Stub.swift.txt).
# Ловит опечатки и несовпадения типов до облачной сборки; настоящую сборку Xcode не заменяет
set -e
A="$(cd "$(dirname "$0")/.." && pwd)"; S="${SWIFTC:-swiftc}"; T=$(mktemp -d); cd "$T"
# р7: замена #selector на Selector("x") — только в копии ниже. В самом коде она роняет приложение на iPhone (лента справа, наклон)
if grep -rn 'Selector("x")' "$A/App"; then echo 'ОШИБКА: Selector("x") в App — вернуть #selector(Ticker.tick(_:)) и @objc'; exit 1; fi
cp "$A/tools/typecheck/Stub.swift.txt" Stub.swift
"$S" -swift-version 5 -parse-as-library -emit-module -module-name Stub Stub.swift -o Stub.swiftmodule
for m in SwiftUI UIKit Photos PhotosUI CoreImage ImageIO QuartzCore UserNotifications CoreGraphics AVFoundation Combine CoreMotion MessageUI; do
  echo '@_exported import Stub' > $m.swift; "$S" -swift-version 5 -parse-as-library -emit-module -module-name $m -I . $m.swift -o $m.swiftmodule
done
for m in StoreKit Security Network; do cp "$A/tools/typecheck/$m.swift.txt" $m.swift; "$S" -swift-version 5 -parse-as-library -emit-module -module-name $m -I . $m.swift -o $m.swiftmodule; done
# модуль Kakao (App/Share/KakaoCard.swift за canImport): заглушка, чтобы проверялась и ветка с карточкой
awk '/^\/\/ MODULE /{f=$3".swift"; next} f{print > f}' "$A/tools/typecheck/Kakao.swift.txt"
for m in KakaoSDKCommon KakaoSDKTemplate KakaoSDKShare; do "$S" -swift-version 5 -parse-as-library -emit-module -module-name $m -I . $m.swift -o $m.swiftmodule; done
cp -r "$A/App" src; sed -i 's/@MainActor @objc func tick/@MainActor func tick/; s/#selector(\([^#]*\)(_:))/Selector("x")/' src/Strip/LoopMotion.swift src/Scene/Tilt.swift
"$S" -swift-version 5 -typecheck -I . $(find src -name '*.swift') && echo "ТИПЫ СХОДЯТСЯ"

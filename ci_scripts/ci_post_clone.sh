#!/bin/sh
# Xcode Cloud: проект не хранится в репо — генерируем его из project.yml (XcodeGen) в папке слота (папка над ci_scripts).
set -e
cd "$(dirname "$0")/.."
brew install xcodegen
xcodegen generate
ls -d *.xcodeproj
# 22.12: модуль Kakao (KakaoCard) включён в project.yml — Xcode Cloud нужен готовый Package.resolved внутри проекта
if grep -q '^packages:' project.yml; then
  SPM="App6.xcodeproj/project.xcworkspace/xcshareddata/swiftpm"
  mkdir -p "$SPM"
  cp ci_scripts/Package.resolved "$SPM/Package.resolved"
fi

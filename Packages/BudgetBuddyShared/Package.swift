// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BudgetBuddyShared",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v26),
        .macOS(.v26)
    ],
    products: [
        .library(name: "BudgetBuddyShared", targets: ["BudgetBuddyShared"]),
    ],
    targets: [
        .target(name: "BudgetBuddyShared"),
    ]
)

// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BudgetBuddySharedUI",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v26),
        .macOS(.v26)
    ],
    products: [
        .library(name: "BudgetBuddySharedUI", targets: ["BudgetBuddySharedUI"]),
    ],
    dependencies: [
        // Update together with Project Package Dependencies
        .package(url: "https://github.com/budget-buddy-org/budget-buddy-contracts.git", from: "6.1.1"),
        .package(path: "../BudgetBuddyShared"),
    ],
    targets: [
        .target(
            name: "BudgetBuddySharedUI",
            dependencies: [
                .product(name: "BudgetBuddyContracts", package: "budget-buddy-contracts"),
                .product(name: "BudgetBuddyShared", package: "BudgetBuddyShared"),
            ]
        ),
    ]
)

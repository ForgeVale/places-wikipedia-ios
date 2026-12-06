// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "PlacesKit",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "PlacesDomain",
            targets: ["PlacesDomain"]
        ),
        .library(
            name: "PlacesData",
            targets: ["PlacesData"]
        ),
        .library(
            name: "PlacesPresentation",
            targets: ["PlacesPresentation"]
        ),
    ],
    targets: [
        .target(
            name: "PlacesDomain"
        ),
        .target(
            name: "PlacesData",
            dependencies: ["PlacesDomain"]
        ),
        .target(
            name: "PlacesPresentation",
            dependencies: ["PlacesDomain"]
        ),
        .testTarget(
            name: "PlacesDomainTests",
            dependencies: ["PlacesDomain"]
        ),
        .testTarget(
            name: "PlacesDataTests",
            dependencies: ["PlacesData", "PlacesDomain"]
        ),
        .testTarget(
            name: "PlacesPresentationTests",
            dependencies: ["PlacesPresentation", "PlacesDomain"]
        ),
    ],
    swiftLanguageModes: [.v6]
)

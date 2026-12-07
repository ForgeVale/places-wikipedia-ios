#import <XCTest/XCTest.h>
#import "NSUserActivity+WMFExtensions.h"

@interface NSUserActivity_WMFExtensions_wmf_activityForWikipediaScheme_Test : XCTestCase
@end

@implementation NSUserActivity_WMFExtensions_wmf_activityForWikipediaScheme_Test

- (void)testURLWithoutWikipediaSchemeReturnsNil {
    NSURL *url = [NSURL URLWithString:@"http://www.foo.com"];
    NSUserActivity *activity = [NSUserActivity wmf_activityForWikipediaScheme:url];
    XCTAssertNil(activity);
}

- (void)testInvalidArticleURLReturnsNil {
    NSURL *url = [NSURL URLWithString:@"wikipedia://en.wikipedia.org/Foo"];
    NSUserActivity *activity = [NSUserActivity wmf_activityForWikipediaScheme:url];
    XCTAssertNil(activity);
}

- (void)testArticleURL {
    NSURL *url = [NSURL URLWithString:@"wikipedia://en.wikipedia.org/wiki/Foo"];
    NSUserActivity *activity = [NSUserActivity wmf_activityForWikipediaScheme:url];
    XCTAssertEqual(activity.wmf_type, WMFUserActivityTypeLink);
    XCTAssertEqualObjects(activity.webpageURL.absoluteString, @"https://en.wikipedia.org/wiki/Foo");
}

// Existing links and activities use "explore", so it must keep opening Home.
- (void)testLegacyExploreURLOpensHome {
    NSURL *url = [NSURL URLWithString:@"wikipedia://explore"];
    NSUserActivity *activity = [NSUserActivity wmf_activityForWikipediaScheme:url];
    XCTAssertEqual(activity.wmf_type, WMFUserActivityTypeHome);
}

- (void)testHomeURL {
    NSURL *url = [NSURL URLWithString:@"wikipedia://home"];
    NSUserActivity *activity = [NSUserActivity wmf_activityForWikipediaScheme:url];
    XCTAssertEqual(activity.wmf_type, WMFUserActivityTypeHome);
}

- (void)testSavedURL {
    NSURL *url = [NSURL URLWithString:@"wikipedia://saved"];
    NSUserActivity *activity = [NSUserActivity wmf_activityForWikipediaScheme:url];
    XCTAssertEqual(activity.wmf_type, WMFUserActivityTypeSavedPages);
}

- (void)testSearchURL {
    NSURL *url = [NSURL URLWithString:@"wikipedia://en.wikipedia.org/w/index.php?search=dog"];
    NSUserActivity *activity = [NSUserActivity wmf_activityForWikipediaScheme:url];
    XCTAssertEqual(activity.wmf_type, WMFUserActivityTypeLink);
    XCTAssertEqualObjects(activity.webpageURL.absoluteString,
                          @"https://en.wikipedia.org/w/index.php?search=dog&title=Special:Search&fulltext=1");
}

@end

@interface NSUserActivity_WMFExtensions_places_DeepLink_Test : XCTestCase
@end

@implementation NSUserActivity_WMFExtensions_places_DeepLink_Test

- (NSUserActivity *)activityForPlacesURLString:(NSString *)urlString {
    NSURL *url = [NSURL URLWithString:urlString];
    XCTAssertNotNil(url);
    NSUserActivity *activity = [NSUserActivity wmf_activityForWikipediaScheme:url];
    XCTAssertNotNil(activity);
    XCTAssertEqual(activity.wmf_type, WMFUserActivityTypePlaces);
    return activity;
}

- (void)testBarePlacesURLHasNoCoordinatePayload {
    NSUserActivity *activity = [self activityForPlacesURLString:@"wikipedia://places"];
    XCTAssertNil(activity.wmf_placesLatitude);
    XCTAssertNil(activity.wmf_placesLongitude);
    XCTAssertNil(activity.wmf_linkURL);
    XCTAssertFalse(activity.shouldSkipOnboarding);
}

- (void)testPlacesURLWithCoordinatesFromPlacesApp {
    NSUserActivity *activity =
        [self activityForPlacesURLString:@"wikipedia://places?lat=52.3547498&lon=4.8339215&name=Amsterdam"];
    XCTAssertEqualWithAccuracy(activity.wmf_placesLatitude.doubleValue, 52.3547498, 1e-7);
    XCTAssertEqualWithAccuracy(activity.wmf_placesLongitude.doubleValue, 4.8339215, 1e-7);
    XCTAssertNil(activity.wmf_linkURL);
    XCTAssertTrue(activity.shouldSkipOnboarding);
}

- (void)testPlacesURLWithoutNameQueryItem {
    NSUserActivity *activity =
        [self activityForPlacesURLString:@"wikipedia://places?lat=40.4380638&lon=-3.7495758"];
    XCTAssertEqualWithAccuracy(activity.wmf_placesLatitude.doubleValue, 40.4380638, 1e-7);
    XCTAssertEqualWithAccuracy(activity.wmf_placesLongitude.doubleValue, -3.7495758, 1e-7);
    XCTAssertTrue(activity.shouldSkipOnboarding);
}

- (void)testPlacesURLFormatsSmallDecimalsAndZero {
    NSUserActivity *tiny =
        [self activityForPlacesURLString:@"wikipedia://places?lat=0.00001&lon=-0.00001"];
    XCTAssertEqualWithAccuracy(tiny.wmf_placesLatitude.doubleValue, 0.00001, 1e-10);
    XCTAssertEqualWithAccuracy(tiny.wmf_placesLongitude.doubleValue, -0.00001, 1e-10);

    NSUserActivity *zero = [self activityForPlacesURLString:@"wikipedia://places?lat=0&lon=0"];
    XCTAssertEqualWithAccuracy(zero.wmf_placesLatitude.doubleValue, 0, 1e-10);
    XCTAssertEqualWithAccuracy(zero.wmf_placesLongitude.doubleValue, 0, 1e-10);
}

- (void)testPlacesURLAcceptsExactCoordinateBoundaries {
    NSUserActivity *maxBounds = [self activityForPlacesURLString:@"wikipedia://places?lat=90&lon=180"];
    XCTAssertEqualWithAccuracy(maxBounds.wmf_placesLatitude.doubleValue, 90, 1e-10);
    XCTAssertEqualWithAccuracy(maxBounds.wmf_placesLongitude.doubleValue, 180, 1e-10);

    NSUserActivity *minBounds = [self activityForPlacesURLString:@"wikipedia://places?lat=-90&lon=-180"];
    XCTAssertEqualWithAccuracy(minBounds.wmf_placesLatitude.doubleValue, -90, 1e-10);
    XCTAssertEqualWithAccuracy(minBounds.wmf_placesLongitude.doubleValue, -180, 1e-10);
}

- (void)testPlacesURLIgnoresEncodedSpecialCharactersInName {
    NSUserActivity *activity =
        [self activityForPlacesURLString:@"wikipedia://places?lat=47.3779&lon=8.5402&name=S%C3%A3o%20Paulo%20%26%20Co"];
    XCTAssertEqualWithAccuracy(activity.wmf_placesLatitude.doubleValue, 47.3779, 1e-7);
    XCTAssertEqualWithAccuracy(activity.wmf_placesLongitude.doubleValue, 8.5402, 1e-7);
}

- (void)testPlacesURLWithWMFArticleURL {
    NSURL *articleURL = [NSURL URLWithString:@"https://en.wikipedia.org/wiki/Dallas"];
    NSURL *url = [NSUserActivity wmf_URLForActivityOfType:WMFUserActivityTypePlaces withArticleURL:articleURL];
    NSUserActivity *activity = [NSUserActivity wmf_activityForWikipediaScheme:url];
    XCTAssertEqual(activity.wmf_type, WMFUserActivityTypePlaces);
    XCTAssertEqualObjects(activity.wmf_linkURL.absoluteString, articleURL.absoluteString);
    XCTAssertNil(activity.wmf_placesLatitude);
    XCTAssertNil(activity.wmf_placesLongitude);
}

- (void)testPlacesURLArticleURLTakesPrecedenceOverCoordinates {
    NSString *urlString =
        @"wikipedia://places?WMFArticleURL=https://en.wikipedia.org/wiki/Dallas&lat=52.3547498&lon=4.8339215&name=Amsterdam";
    NSUserActivity *activity = [self activityForPlacesURLString:urlString];
    XCTAssertEqualObjects(activity.wmf_linkURL.host, @"en.wikipedia.org");
    XCTAssertNil(activity.wmf_placesLatitude);
    XCTAssertNil(activity.wmf_placesLongitude);
}

- (void)testPlacesURLRejectsInvalidLatitude {
    NSUserActivity *activity = [self activityForPlacesURLString:@"wikipedia://places?lat=91&lon=0"];
    XCTAssertNil(activity.wmf_placesLatitude);
    XCTAssertNil(activity.wmf_placesLongitude);
}

- (void)testPlacesURLRejectsInvalidLongitude {
    NSUserActivity *activity = [self activityForPlacesURLString:@"wikipedia://places?lat=0&lon=181"];
    XCTAssertNil(activity.wmf_placesLatitude);
    XCTAssertNil(activity.wmf_placesLongitude);
}

- (void)testPlacesURLRejectsNonNumericCoordinates {
    NSUserActivity *activity = [self activityForPlacesURLString:@"wikipedia://places?lat=foo&lon=4"];
    XCTAssertNil(activity.wmf_placesLatitude);
    XCTAssertNil(activity.wmf_placesLongitude);
}

- (void)testPlacesURLRejectsNonFiniteCoordinates {
    NSUserActivity *nanActivity = [self activityForPlacesURLString:@"wikipedia://places?lat=nan&lon=0"];
    XCTAssertNil(nanActivity.wmf_placesLatitude);
    XCTAssertNil(nanActivity.wmf_placesLongitude);

    NSUserActivity *infActivity = [self activityForPlacesURLString:@"wikipedia://places?lat=0&lon=inf"];
    XCTAssertNil(infActivity.wmf_placesLatitude);
    XCTAssertNil(infActivity.wmf_placesLongitude);
}

- (void)testPlacesURLRejectsMissingCoordinate {
    NSUserActivity *missingLon = [self activityForPlacesURLString:@"wikipedia://places?lat=52.3547498"];
    XCTAssertNil(missingLon.wmf_placesLatitude);
    XCTAssertNil(missingLon.wmf_placesLongitude);

    NSUserActivity *missingLat = [self activityForPlacesURLString:@"wikipedia://places?lon=4.8339215"];
    XCTAssertNil(missingLat.wmf_placesLatitude);
    XCTAssertNil(missingLat.wmf_placesLongitude);
}

- (void)testPlacesURLRejectsWhitespaceInCoordinates {
    NSUserActivity *activity = [self activityForPlacesURLString:@"wikipedia://places?lat=%2052.35&lon=4.83"];
    XCTAssertNil(activity.wmf_placesLatitude);
    XCTAssertNil(activity.wmf_placesLongitude);
}

@end

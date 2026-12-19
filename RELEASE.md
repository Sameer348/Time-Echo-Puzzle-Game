# Release guide

IDs: Android `applicationId` and iOS bundle ID are both **`com.timeecho.puzzleplatformer.timegame`**. Version comes from `version:` in `pubspec.yaml` (`1.0.0+1`): bump the `+N` build number for every upload.

## Android (Google Play)

Signing is read from `android/key.properties` (git-ignored) pointing to `android/app/upload-keystore.jks` (git-ignored, alias `upload`). A backup copy lives outside the repo; keep it safe — losing it means you cannot update the app (unless Play App Signing resets the upload key).

To create a new keystore on another machine:

```bash
keytool -genkeypair -v -keystore android/app/upload-keystore.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

and write `android/key.properties`:

```
storePassword=<your password>
keyPassword=<your password>
keyAlias=upload
storeFile=upload-keystore.jks
```

Build the signed bundle:

```bash
flutter build appbundle --release
```

Output: `build/app/outputs/bundle/release/app-release.aab`. Without `key.properties` the build is debug-signed and Play will reject it.

Play Console steps: create app → upload the AAB to Internal testing first → fill store listing from `store/listing/google_play.md` → Data safety: "No data collected" → Content rating questionnaire → Target audience 13+ → Countries → Production.

Target SDK follows Flutter's `flutter.targetSdkVersion` (API 35+ with Flutter 3.47), which meets Play's current requirement. Permissions in the release manifest: none requested by the app (only an AndroidX-internal broadcast permission).

## iOS (App Store Connect)

1. Open `ios/Runner.xcworkspace` in Xcode.
2. Runner target → Signing & Capabilities → choose your Team, keep "Automatically manage signing", bundle ID `com.timeecho.puzzleplatformer.timegame`.
3. In App Store Connect create the app with that bundle ID (exclude any countries you do not want under Pricing and Availability).
4. Build: `flutter build ipa --release` (or in Xcode: Product → Archive).
5. Upload: Xcode Organizer → Distribute App → App Store Connect, or drag `build/ios/ipa/*.ipa` into Transporter.
6. Fill the listing from `store/listing/app_store.md`, App Privacy: **Data Not Collected**, age rating 4+.
7. Add screenshots (`store/ios/screenshots/iphone_6.9`, `ipad_13`), select the build, Submit for Review.

Deployment target iOS 15. Orientation: landscape only; iPad requires full screen (`UIRequiresFullScreen`). No permissions or capabilities are requested. `ITSAppUsesNonExemptEncryption = false` is set.

## Privacy policy URL

`docs/privacy-policy.html` is ready for GitHub Pages. Turn Pages on (repo Settings → Pages → Deploy from branch `main`, folder `/docs`); the URL then is
`https://sameer348.github.io/Time-Echo-Puzzle-Game/privacy-policy.html`.

## Checklist

- [x] 100 levels, all proven solvable by `test/levels_test.dart`
- [x] `flutter analyze` clean, `flutter test` passing
- [x] No ads, analytics, login, network or tracking SDKs
- [x] Local save only (SharedPreferences), excluded from cloud backup
- [x] Signed release AAB builds
- [x] Icons (Android adaptive + iOS set), launch screens, landscape config
- [x] Store texts, feature graphic, captioned screenshots (phone, 7" and 10" tablet, iPhone 6.9", iPad 13")
- [ ] Turn on GitHub Pages for the privacy policy URL
- [ ] Play on a real Android device and a real iPhone before submitting
- [ ] iOS signing with your Apple team, archive and upload
- [ ] Play Console and App Store Connect forms (content rating, data safety, pricing)

Neither store has reviewed or approved this app yet.

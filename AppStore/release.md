# Release Tile Score

Merge ordinary changes into `main` as usual. CI runs the Swift and release tests. Release Please collects releasable commits such as `feat:` and `fix:` into a pull request. It proposes **1.0.0** for the first release.

**Merge the Release Please PR only when you want to ship.** The workflow publishes a GitHub release and checks that its tag, version, and commit match the merge. Pushing a tag or publishing a release by hand does not start the job.

The Mac job signs the build and uploads it to TestFlight. After processing, the job verifies that App Store Connect marks the exact iOS version and build number as `VALID`. It then checks for an iOS version in `WAITING_FOR_REVIEW` or `IN_REVIEW`. If it finds none, it submits the new build for App Review and requests automatic release after approval.

If another iOS version is waiting for review or in review, the job leaves the new build in TestFlight and skips submission. The job summary lists the version under review, its state, and the new build's tag and number. **The workflow does not retry automatically.**

To replace the earlier version before it ships, [remove it from review](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/remove-a-submission-from-review/) and update the listing. Resubmitting restarts review. To ship both versions, wait until the earlier version is ready for distribution. Then [submit the uploaded build manually](#submit-an-uploaded-build-without-rebuilding) with the tag and build number from the summary.

If the review lookup fails, the job stops after upload. Check App Store Connect and use the same manual submission steps once the issue is resolved.

## Before the first release

1. Create the App Store Connect record for `co.sfng.tilescore` under team `7L6S5824AF`. Complete the [store listing and review checklist](README.md#before-submission), including screenshots, support and privacy URLs, and review contact details. The workflow preserves this listing. On updates, it uses the release notes for English (US) What's New. Check the proposed changelog for customer-facing language before merging.
2. Keep **Allow GitHub Actions to create and approve pull requests** on in [Actions settings](https://github.com/5amfung/tile-score/settings/actions). The default token can stay read-only.
3. Add the following [Actions secrets](https://github.com/5amfung/tile-score/settings/secrets/actions). Use a team API key with access to upload builds and submit versions for review. Never commit keys, certificates, profiles, or passwords.

| Secret | Value |
| --- | --- |
| `ASC_KEY_ID` | App Store Connect API key ID |
| `ASC_ISSUER_ID` | Team issuer ID |
| `ASC_PRIVATE_KEY` | Full raw .p8 text including the PEM header, newlines, and footer |
| `IOS_DISTRIBUTION_CERTIFICATE_BASE64` | Single-line Base64 of the Apple Distribution .p12 including its private key |
| `IOS_DISTRIBUTION_CERTIFICATE_PASSWORD` | Password for the .p12 |
| `IOS_PROVISIONING_PROFILE_BASE64` | Single-line Base64 of the App Store profile for Tile Score and the same certificate |

Confirm the build's export compliance answer before submission. Set the [Actions variable](https://github.com/5amfung/tile-score/settings/variables/actions) `IOS_USES_NON_EXEMPT_ENCRYPTION` to `true` or `false` if Apple needs the answer. The workflow makes no default declaration.

## Verify or recover a release

Open **Actions → Release Please** for the merge commit. On ordinary merges the App Store job is skipped. On a release merge, compare the tag and the uploaded build number with the version in App Store Connect.

If delivery fails before upload, fix the configuration and use **Re-run failed jobs** on the original release run. This uses the original commit and its pinned tools. Re-running Release Please itself does not recreate an existing release.

### Submit an uploaded build without rebuilding

If the log says `UPLOAD SUCCEEDED` and shows a delivery UUID, check [Tile Score in App Store Connect](https://appstoreconnect.apple.com/apps/6848328942/testflight/ios) before retrying. Re-running the upload job can allocate a new build number.

Once Apple has processed the build, check that the listing is complete and the version has not already been submitted.

**Both methods submit the selected build for App Review and request automatic release after approval.** Choose one. Both check the published GitHub release and the exact iOS build in App Store Connect. They skip signing and binary upload. They stop if the build is missing or still processing, or if the editable version is newer or waiting for review.

#### Run the workflow on GitHub

1. Open [Actions → iOS App Store release](https://github.com/5amfung/tile-score/actions/workflows/ios-app-store-release.yml) and select **Run workflow**.
2. Choose the `main` branch. The workflow uses the tools on `main` and checks the manifest at the release tag.
3. Enter the published `release_tag` and the exact `existing_build_number` from the job summary. For Tile Score 1.0.0 build 1, enter `v1.0.0` and `1`.
4. Select **Run workflow** to submit the build.

#### Local fallback

Use a checkout with the recovery lane, Ruby 3.4 and an authenticated GitHub CLI. Export `ASC_KEY_ID` and `ASC_ISSUER_ID` in your shell. If Apple still needs an export compliance answer, set `IOS_USES_NON_EXEMPT_ENCRYPTION` to the confirmed value from the release run.

Replace the key path with the location of your team API key. For another release, use its published tag and the exact build number from the job summary.

```sh
bundle install
ASC_PRIVATE_KEY="$(cat /path/to/AuthKey.p8)" \
  bundle exec fastlane submit_existing release_tag:v1.0.0 existing_build_number:1
```

### Offline checks

Run the offline checks on macOS with Xcode 27.2 or later and Ruby 3.4.

```sh
make test
bundle install
bundle exec ruby fastlane/release_test.rb
```

The release tests use temporary files and simulated signing and Apple services. They require no credentials and upload nothing.

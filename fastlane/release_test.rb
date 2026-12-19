require "minitest/autorun"
require "fastlane"
require "fastlane_core/itunes_transporter"
require "open3"
require "tmpdir"

Fastlane.load_actions

class ReleaseTest < Minitest::Test
  def setup
    @env = ENV.to_h
    @dir = Dir.mktmpdir
    ENV.update(
      "HOME" => @dir, "PATH" => "#{@dir}:#{ENV.fetch('PATH')}", "GITHUB_STEP_SUMMARY" => "#{@dir}/summary",
      "RELEASE_VERSION" => "1.2.3", "RELEASE_TAG" => "v1.2.3",
      "RELEASE_SHA" => "a" * 40, "GITHUB_SHA" => "a" * 40, "GITHUB_REPOSITORY" => "test/tile-score",
      "RELEASE_BODY" => "## 1.2.3\n### Fixes\n* **timer:** Resume play ([#3](https://example.com/3)) ([abcdef0](https://example.com/abc))",
      "ASC_KEY_ID" => "key", "ASC_ISSUER_ID" => "issuer", "ASC_PRIVATE_KEY" => "raw\nkey",
      "IOS_DISTRIBUTION_CERTIFICATE_BASE64" => "dGVzdA==", "IOS_DISTRIBUTION_CERTIFICATE_PASSWORD" => "test",
      "IOS_PROVISIONING_PROFILE_BASE64" => "dGVzdA==", "IOS_USES_NON_EXEMPT_ENCRYPTION" => ""
    )
    @uploads = []
  end

  def teardown
    ENV.replace(@env)
    FileUtils.remove_entry(@dir)
  end

  def fake(name, script)
    path = File.join(@dir, name)
    File.write(path, "#!/bin/bash\nset -eu\n" + script)
    File.chmod(0o700, path)
  end

  def test_only_accepts_the_matching_published_release_on_main
    fake("git", <<~'SH')
      case "$*" in
        "rev-parse HEAD") echo "${HEAD_SHA:-$GITHUB_SHA}" ;;
        "rev-parse refs/tags/v1.2.3^{commit}") echo "${TAG_SHA:-$GITHUB_SHA}" ;;
        "merge-base --is-ancestor $GITHUB_SHA origin/main") exit "${UNREACHABLE:-0}" ;;
        *) exit 2 ;;
      esac
    SH
    fake("gh", <<~'SH')
      [[ "$*" == "api repos/test/tile-score/releases/tags/v1.2.3" ]]
      echo "$RELEASE_JSON"
    SH
    release = { tag_name: "v1.2.3", published_at: "2026-01-01", draft: false, prerelease: false }
    ENV["RELEASE_JSON"] = JSON.generate(release)
    manifest = File.join(@dir, ".release-please-manifest.json")
    File.write(manifest, '{".":"1.2.3"}')
    script = File.expand_path("../.github/scripts/verify-release.rb", __dir__)
    verify = ->(env = {}) { Open3.capture3(env, RbConfig.ruby, script, chdir: @dir).last.success? }
    assert verify.call
    { "RELEASE_SHA" => "b" * 40, "HEAD_SHA" => "c" * 40, "TAG_SHA" => "d" * 40,
      "RELEASE_TAG" => "1.2.3", "UNREACHABLE" => "1" }.each do |key, value|
      refute verify.call(key => value), key
    end
    { draft: true, prerelease: true, published_at: nil, tag_name: "v1.2.2" }.each do |key, value|
      refute verify.call("RELEASE_JSON" => JSON.generate(release.merge(key => value))), key
    end
    File.write(manifest, '{".":"1.2.2"}')
    refute verify.call
  end

  def run_lane(previous_build: 41, processing_fails: false, review_state: nil, app_found: true, lookup_fails: false, build_state: "VALID")
    fake("security", <<~'SH')
      case "$1" in
        list-keychains) echo '    "login.keychain-db"' ;;
        cms) echo '{"UUID":"11111111-2222-3333-4444-555555555555","Entitlements":{"application-identifier":"7L6S5824AF.co.sfng.tilescore"}}' ;;
        delete-keychain) touch "$HOME/deleted" ;;
      esac
    SH
    fake("xcodebuild", <<~'SH')
      if [[ "$1" == archive ]]; then
        printf '%s\n' "$@" > "$HOME/archive-args"
        exit "${ARCHIVE_STATUS:-0}"
      fi
      [[ "$1" == -exportArchive ]]
      cp "$5" "$HOME/export.plist"
      mkdir -p "$7/Payload/Tile Score.app"
      cd "$7"
      echo "{\"CFBundleIdentifier\":\"${APP_ID:-co.sfng.tilescore}\",\"CFBundleShortVersionString\":\"${VERSION:-1.2.3}\",\"CFBundleVersion\":\"${BUILD:-42}\"}" |
        plutil -convert xml1 -o "Payload/Tile Score.app/Info.plist" -
      zip -qr "Tile Score.ipa" Payload
    SH

    actions = Fastlane::Actions
    key = lambda do |config|
      assert_equal ["key", "issuer", "raw\nkey"], config.values.values_at(:key_id, :issuer_id, :key_content)
      { key_id: "key" }
    end
    latest = lambda do |config|
      assert_equal 0, config[:initial_build_number]
      previous_build
    end
    pilot = lambda do |config|
      @uploads << [:testflight, config.values]
      raise "Processing failed" if processing_fails
    end
    deliver = ->(config) { @uploads << [:app_store, config.values] }
    app = Spaceship::ConnectAPI::App.new("123", {})
    find = lambda do |id|
      assert_equal "co.sfng.tilescore", id
      assert_equal [:testflight], @uploads.map(&:first)
      app if app_found
    end
    builds = lambda do |**query|
      assert_equal({ app_id: "123", version: "1.2.3", build_number: (previous_build + 1).to_s, platform: "IOS" }, query)
      [Spaceship::ConnectAPI::Build.new("789", { "processingState" => build_state })]
    end
    versions = lambda do |**query|
      assert_equal({ filter: { platform: "IOS", appVersionState: "WAITING_FOR_REVIEW,IN_REVIEW" }, includes: nil }, query)
      raise "Version lookup failed" if lookup_fails
      next [] unless review_state

      [Spaceship::ConnectAPI::AppStoreVersion.new("456", { "versionString" => "1.2.2", "appVersionState" => review_state })]
    end
    actions::AppStoreConnectApiKeyAction.stub(:run, key) do
      actions::LatestTestflightBuildNumberAction.stub(:run, latest) do
        actions::UploadToTestflightAction.stub(:run, pilot) do
          actions::UploadToAppStoreAction.stub(:run, deliver) do
            Spaceship::ConnectAPI::App.stub(:find, find) do
              Spaceship::ConnectAPI::Build.stub(:all, builds) do
                app.stub(:get_app_store_versions, versions) do
                  file = Fastlane::FastFile.new(File.join(__dir__, "Fastfile"))
                  capture_subprocess_io { file.runner.execute(:release) }
                end
              end
            end
          end
        end
      end
    end
  end

  def test_uploads_once_and_submits_the_verified_build_with_automatic_release
    run_lane
    summary = File.read(ENV.fetch("GITHUB_STEP_SUMMARY"))
    assert_includes summary, "Tile Score v1.2.3 (42)"
    assert_includes summary, "Submitted for App Review"
    assert_equal [:testflight, :app_store], @uploads.map(&:first)
    pilot, deliver = @uploads.map(&:last)
    assert_equal "Tile Score.ipa", File.basename(pilot.fetch(:ipa))
    assert_equal false, pilot[:skip_waiting_for_build_processing]
    assert_equal true, pilot[:skip_submission]
    assert_equal "co.sfng.tilescore", pilot[:app_identifier]
    expected = {
      app_identifier: "co.sfng.tilescore", app_version: "1.2.3", build_number: "42",
      submit_for_review: true, automatic_release: true, force: true, skip_binary_upload: true,
      skip_screenshots: true, skip_metadata: false, run_precheck_before_submit: false,
      release_notes: { "en-US" => "• timer: Resume play" }, submission_information: {}
    }
    assert_equal expected, deliver.slice(*expected.keys)
    args = File.readlines("#{@dir}/archive-args", chomp: true)
    %w[CODE_SIGN_STYLE=Manual MARKETING_VERSION=1.2.3 CURRENT_PROJECT_VERSION=42].each { |arg| assert_includes args, arg }
    options = JSON.parse(`plutil -convert json -o - "#{@dir}/export.plist"`)
    assert_equal "app-store-connect", options["method"]
    assert_equal "manual", options["signingStyle"]
    assert_equal false, options["manageAppVersionAndBuildNumber"]
    assert_empty Dir["#{@dir}/Library/**/*.mobileprovision"]
    assert File.exist?("#{@dir}/deleted")
  end

  def test_first_build_uses_the_explicit_export_compliance_answer
    ENV["BUILD"] = "1"
    ENV["IOS_USES_NON_EXEMPT_ENCRYPTION"] = "false"
    run_lane(previous_build: 0)
    deliver = @uploads.last.last
    assert_equal "1", deliver[:build_number]
    assert_equal({ export_compliance_uses_encryption: false }, deliver[:submission_information])
  end

  %w[WAITING_FOR_REVIEW IN_REVIEW].each do |state|
    define_method("test_uploads_without_submitting_when_an_ios_version_is_#{state.downcase}") do
      run_lane(review_state: state)
      assert_equal [:testflight], @uploads.map(&:first)
      assert_equal false, @uploads.first.last[:skip_waiting_for_build_processing]
      summary = File.read(ENV.fetch("GITHUB_STEP_SUMMARY"))
      assert_includes summary, "Skipped App Review"
      assert_includes summary, "1.2.2"
      assert_includes summary, state
      assert_includes summary, "release_tag=v1.2.3"
      assert_includes summary, "existing_build_number=42"
      refute_includes summary, "Submitted"
    end
  end

  def test_missing_app_prevents_submission
    error = assert_raises(RuntimeError) { run_lane(app_found: false) }
    assert_includes error.message, "Cannot find co.sfng.tilescore"
    assert_equal [:testflight], @uploads.map(&:first)
  end

  def test_invalid_build_never_reports_success_or_suggests_manual_submission
    error = assert_raises(RuntimeError) { run_lane(build_state: "INVALID", review_state: "IN_REVIEW") }
    assert_includes error.message, "1.2.3 (42)"
    assert_includes error.message, "INVALID"
    assert_equal [:testflight], @uploads.map(&:first)
    summary = File.read(ENV.fetch("GITHUB_STEP_SUMMARY"))
    refute_includes summary, "Uploaded and processed"
    refute_includes summary, "existing_build_number"
  end

  def test_version_lookup_failure_prevents_submission
    error = assert_raises(RuntimeError) { run_lane(lookup_fails: true) }
    assert_includes error.message, "Version lookup failed"
    assert_equal [:testflight], @uploads.map(&:first)
    refute_includes File.read(ENV.fetch("GITHUB_STEP_SUMMARY")), "App Review"
  end

  def test_automatic_submission_validates_notes_and_compliance_before_archive
    ENV["RELEASE_BODY"] = ""
    error = assert_raises(RuntimeError) { run_lane }
    assert_includes error.message, "release notes"
    ENV.update("RELEASE_BODY" => "Bug fixes", "IOS_USES_NON_EXEMPT_ENCRYPTION" => "invalid")
    assert_raises(KeyError) { run_lane }
    refute File.exist?("#{@dir}/archive-args")
    assert_empty @uploads
  end

  def test_altool_resume_file_error_requires_explicit_upload_success
    fake("altool", <<~'SH')
      echo "ERROR: [ContentDelivery.Uploader.779EC35300] Failed to create URL for 'CDUploaderStateInfoResumeFilePath'. The file doesn’t exist. (4) The file doesn’t exist."
      if [[ "$1" == success ]]; then
        echo "UPLOAD SUCCEEDED with no errors"
      fi
    SH

    capture_subprocess_io do
      refute FastlaneCore::AltoolTransporterExecutor.new.execute("altool error", false)
      assert FastlaneCore::AltoolTransporterExecutor.new.execute("altool success", false)
    end
  end

  def submit_existing(build: "1", state: "VALID", draft: "1.0", review: "PREPARE_FOR_SUBMISSION", tag: "v1.0.0")
    %w[IOS_DISTRIBUTION_CERTIFICATE_BASE64 IOS_DISTRIBUTION_CERTIFICATE_PASSWORD
       IOS_PROVISIONING_PROFILE_BASE64 RELEASE_BODY RELEASE_VERSION].each { |key| ENV.delete(key) }
    ENV["IOS_USES_NON_EXEMPT_ENCRYPTION"] = "false"
    ENV.update("ASC_KEY_ID" => "key", "ASC_ISSUER_ID" => "issuer", "ASC_PRIVATE_KEY" => "raw key")
    fake("gh", <<~'SH')
      [[ "$*" == "api repos/5amfung/tile-score/releases/tags/v1.0.0" ]]
      echo '{"tag_name":"v1.0.0","published_at":"2026-12-18","draft":false,"prerelease":false,"body":"First release"}'
    SH
    app = Spaceship::ConnectAPI::App.new("123", {})
    listing = Spaceship::ConnectAPI::AppStoreVersion.new("456", { "versionString" => draft, "appVersionState" => review })
    lookup = lambda do |**query|
      assert_equal({ app_id: "123", version: "1.0.0", build_number: "1", platform: "IOS" }, query)
      state ? [Spaceship::ConnectAPI::Build.new("789", { "processingState" => state })] : []
    end
    actions = Fastlane::Actions
    actions::AppStoreConnectApiKeyAction.stub(:run, { key_id: "key" }) do
      Spaceship::ConnectAPI::App.stub(:find, ->(id) { assert_equal "co.sfng.tilescore", id; app }) do
        app.stub(:get_edit_app_store_version, listing) do
          Spaceship::ConnectAPI::Build.stub(:all, lookup) do
            actions::UploadToAppStoreAction.stub(:run, ->(config) { @uploads << config.values }) do
              lane = Fastlane::FastFile.new(File.join(__dir__, "Fastfile"))
              capture_subprocess_io { lane.runner.execute(:submit_existing, nil, release_tag: tag, existing_build_number: build) }
            end
          end
        end
      end
    end
  end

  def test_submits_the_existing_build_without_signing_or_uploading
    submit_existing
    assert_equal 1, @uploads.size
    expected = {
      app_identifier: "co.sfng.tilescore", app_version: "1.0.0", build_number: "1",
      skip_binary_upload: true, skip_screenshots: true, skip_metadata: false,
      submit_for_review: true, automatic_release: true, submission_information: { export_compliance_uses_encryption: false }
    }
    assert_equal expected, @uploads.first.slice(*expected.keys)
  end

  def test_recovery_stops_before_submission_for_an_unsafe_release_build_or_draft
    {
      { build: "latest" } => /positive existing_build_number/,
      { tag: "v1.0.0-beta" } => /stable vX.Y.Z tag/,
      { state: nil } => /processed, valid iOS build/,
      { state: "PROCESSING" } => /processed, valid iOS build/,
      { state: "INVALID" } => /processed, valid iOS build/,
      { draft: "1.1.0" } => /Cannot replace App Store version/,
      { draft: "invalid" } => /Cannot replace App Store version/,
      { review: "WAITING_FOR_REVIEW" } => /waiting for review/
    }.each do |options, message|
      error = assert_raises(RuntimeError) { submit_existing(**options) }
      assert_match message, error.message
      assert_empty @uploads
    end
  end

  def test_processing_failure_prevents_submission
    assert_raises(RuntimeError) { run_lane(processing_fails: true) }
    assert_equal [:testflight], @uploads.map(&:first)
    summary = File.read(ENV.fetch("GITHUB_STEP_SUMMARY"))
    refute_includes summary, "Uploaded and processed"
    refute_includes summary, "App Review"
  end

  def test_missing_signing_secret_stops_before_archive
    ENV["IOS_PROVISIONING_PROFILE_BASE64"] = ""
    error = assert_raises(RuntimeError) { run_lane }
    assert_includes error.message, "IOS_PROVISIONING_PROFILE_BASE64"
    refute File.exist?("#{@dir}/archive-args")
    assert_empty @uploads
  end

  %w[APP_ID VERSION BUILD].each do |key|
    define_method("test_rejects_wrong_#{key.downcase}_before_upload") do
      ENV[key] = "wrong"
      error = assert_raises(RuntimeError) { run_lane }
      assert_match(/in exported IPA/, error.message)
      assert_empty @uploads
    end
  end

  def test_cleans_up_on_archive_failure
    ENV["ARCHIVE_STATUS"] = "1"
    assert_raises(FastlaneCore::Interface::FastlaneShellError) { run_lane }
    assert_empty @uploads
    assert_empty Dir["#{@dir}/Library/**/*.mobileprovision"]
    assert File.exist?("#{@dir}/deleted")
  end
end

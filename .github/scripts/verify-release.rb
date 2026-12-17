require "json"
require "open3"

def read_command(*command)
  output, status = Open3.capture2(*command)
  abort "Failed to run #{command.join(' ')}" unless status.success?
  output.strip
end

sha = ENV.fetch("RELEASE_SHA")
tag = ENV.fetch("RELEASE_TAG")
version = ENV.fetch("RELEASE_VERSION")
abort "Expected a stable vX.Y.Z tag" unless version.match?(/\A(?:0|[1-9]\d*)(?:\.(?:0|[1-9]\d*)){2}\z/) && tag == "v#{version}"
abort "Release SHA differs from push" unless sha == ENV.fetch("GITHUB_SHA")
abort "Wrong checkout" unless read_command("git", "rev-parse", "HEAD") == sha
abort "Wrong tag target" unless read_command("git", "rev-parse", "refs/tags/#{tag}^{commit}") == sha
abort "Release is not on main" unless system("git", "merge-base", "--is-ancestor", sha, "origin/main")
abort "Wrong manifest version" unless JSON.parse(File.read(".release-please-manifest.json"))["."] == version

release = JSON.parse(read_command("gh", "api", "repos/#{ENV.fetch('GITHUB_REPOSITORY')}/releases/tags/#{tag}"))
unless release["tag_name"] == tag && release["published_at"] && release["draft"] == false && release["prerelease"] == false
  abort "Expected a published, stable GitHub release for #{tag}"
end

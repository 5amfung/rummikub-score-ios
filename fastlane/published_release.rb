require "json"
require "open3"

module PublishedRelease
  STABLE_TAG = /\Av(?:0|[1-9]\d*)(?:\.(?:0|[1-9]\d*)){2}\z/

  def self.fetch(repository, tag)
    raise "Expected a stable vX.Y.Z tag" unless tag.match?(STABLE_TAG)

    output, status = Open3.capture2("gh", "api", "repos/#{repository}/releases/tags/#{tag}")
    raise "Cannot read GitHub release #{tag}" unless status.success?
    release = JSON.parse(output)
    unless release["tag_name"] == tag && release["published_at"] && release["draft"] == false && release["prerelease"] == false
      raise "Expected a published, stable GitHub release for #{tag}"
    end
    release
  end
end

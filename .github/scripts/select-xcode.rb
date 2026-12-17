require "open3"

versions = Dir["/Applications/Xcode*.app"].map do |app|
  version, status = Open3.capture2("plutil", "-extract", "CFBundleShortVersionString", "raw", "#{app}/Contents/Info.plist")
  [Gem::Version.new(version.strip), app] if status.success?
end.compact

version, app = versions.max
abort "Tile Score requires Xcode 27.2 or newer" unless version && version >= Gem::Version.new("27.2")
warn "Using Xcode #{version} in #{app}"
puts "DEVELOPER_DIR=#{app}/Contents/Developer"

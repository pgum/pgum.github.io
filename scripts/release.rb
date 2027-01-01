require "open3"
require_relative "../src/_lib/site_domain"

def git(*args)
  output, status = Open3.capture2("git", *args)
  abort "Git #{args.first} failed" unless status.success?
  output.strip
end

stable = /\A(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\z/
versions = git("tag", "--list", "v*").lines.map { |tag| tag.strip.delete_prefix("v") }
current = versions.grep(stable).map { |v| v.split(".").map(&:to_i) }.max || [0, 0, 0]
major, minor, patch = current
request = ENV.fetch("SITE_RELEASE", "")
version = case request
          when "", "patch" then [major, minor, patch + 1]
          when "minor" then [major, minor + 1, 0]
          when "major" then [major + 1, 0, 0]
          when stable then request.split(".").map(&:to_i)
          else abort "Usage: make release [patch|minor|major|X.Y.Z]"
          end
abort "Choose a version newer than v#{current.join('.')}" unless (version <=> current).positive?

commit = git("rev-parse", "HEAD")
abort "Commit or set aside local edits before releasing" unless git("status", "--porcelain").empty?
abort "Release checks failed" unless system(ENV.fetch("MAKE", "make"), "check")
abort "Repository changed during QA" unless git("rev-parse", "HEAD") == commit && git("status", "--porcelain").empty?

tag = "v#{version.join('.')}"
git("tag", "-a", tag, "-m", "#{SiteDomain.host} #{tag}", commit)
puts "Created local tag #{tag} at #{commit[0, 10]}"

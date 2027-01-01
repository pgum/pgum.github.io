require_relative "link_checker"

# Use the built homepage for local targets and deterministic HTTP responses.
class FixtureLinks < LinkChecker
  def fetch(url)
    case url.path
    when "/redirect"
      response = Net::HTTPFound.new("1.1", "302", "Found")
      response["location"] = "/gone"
      response
    when "/gone" then Net::HTTPGone.new("1.1", "410", "Gone")
    when "/blocked" then Net::HTTPForbidden.new("1.1", "403", "Forbidden")
    else raise "Unexpected request: #{url}"
    end
  end
end

doc = Nokogiri::HTML5.parse(<<~HTML)
  <a id="ok" href="#ok">Valid</a>
  <a href="#missing">Missing anchor</a>
  <a href="/nonexistent-page/">Missing page</a>
  <a href="https://example.org/redirect#one">Gone</a>
  <a href="https://example.org/redirect#two">Same destination</a>
  <a href="https://example.org/blocked">Restricted</a>
HTML
checker = FixtureLinks.new({"/" => doc}, "https://example.com", [], [])
warnings = []
checker.check { |message| warnings << message }
expected = ["#missing (missing anchor)", "/nonexistent-page/ (missing file or page)",
            "https://example.org/redirect (broken: HTTP 410)", "https://example.org/blocked (unverified: HTTP 403)"]
abort "Unexpected link warnings: #{warnings}" unless warnings == expected.map { |item| "/ -> #{item}" }.sort

require "uri"
require "yaml"

module SiteDomain
  def self.host(root = File.expand_path("../..", __dir__))
    cname = File.join(root, "CNAME")
    domain = File.read(cname).strip if File.file?(cname)
    return domain unless domain.to_s.empty?

    config = YAML.safe_load_file(File.join(root, "src", "_config.yml"))
    URI.parse(config.fetch("url")).host or raise "Missing host in site URL"
  end
end

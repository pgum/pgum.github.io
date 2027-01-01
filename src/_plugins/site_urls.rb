require_relative "../_lib/site_domain"

Jekyll::Hooks.register :site, :after_init do |site|
  config = site.config
  host = SiteDomain.host
  config["title"] = config["url-pretty"] = host
  config["url"] = "https://#{host}" unless site.config["serving"] && Jekyll.env == "development"
  config["url-source"] = "#{config.fetch('repository_url')}/tree/#{config.fetch('repository_branch')}/src"
end

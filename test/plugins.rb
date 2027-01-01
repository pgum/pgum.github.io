require "jekyll"
require "tmpdir"
require "./src/_plugins/include_absolute"
require "./src/_plugins/code_snippets"

Dir.mktmpdir do |source|
  config = Jekyll.configuration("config" => "src/_config.yml", "source" => source,
                                 "disable_disk_cache" => true)
  site = Jekyll::Site.new(config)
  Dir.mkdir("#{source}/code")
  File.write("#{source}/code/sample.txt", "first\nsecond\nthird\n")
  File.write("#{source}/message.txt", "Hello {{ include.name }}")
  render = lambda do |markup|
    Liquid::Template.parse(markup).render!({"site" => config}, registers: {site: site})
  end

  ["message.txt", "'message.txt'"].each do |file|
    result = render.call("{% include_absolute #{file} name='reader' %}")
    abort "Include failed: #{result}" unless result == "Hello reader"
  end

  snippet = render.call("{% code sample.txt cfrom=2 cto=3 noshell=true noout=true %}")
  abort "Wrong line range: #{snippet}" unless snippet.include?("\nsecond\nthird\n") && !snippet.include?("first")
  abort "Missing source URL" unless snippet.include?("#{config['url-source']}/code/sample.txt")
  selected = render.call("{% code sample.txt clines='1,3' noheader=true noshell=true noout=true %}")
  abort "Wrong line selection" unless selected.include?("\nfirst\nthird\n") && !selected.include?("sample.txt")
end
puts "Checked includes, snippet ranges, line selection and source URLs"

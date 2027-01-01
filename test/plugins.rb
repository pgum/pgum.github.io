require "jekyll"
require "tmpdir"
require "stringio"
require "./src/_plugins/include_absolute"
require "./src/_plugins/code_snippets"
require "./src/_plugins/site_urls"

Dir.mktmpdir do |source|
  config = Jekyll.configuration("config" => "src/_config.yml", "source" => source,
                                 "disable_disk_cache" => true)
  site = Jekyll::Site.new(config)
  Dir.mkdir("#{source}/code")
  File.write("#{source}/code/sample.txt", "first\nsecond\nthird\n")
  File.write("#{source}/message.txt", "Hello {{ include.name }}")
  render = lambda do |markup|
    Liquid::Template.parse(markup).render!({"site" => site.config}, registers: {site: site})
  end

  ["message.txt", "'message.txt'"].each do |file|
    result = render.call("{% include_absolute #{file} name='reader' %}")
    abort "Include failed: #{result}" unless result == "Hello reader"
  end

  snippet = render.call("{% code sample.txt cfrom=2 cto=3 noshell=true noout=true %}")
  abort "Wrong line range: #{snippet}" unless snippet.include?("\nsecond\nthird\n") && !snippet.include?("first")
  abort "Missing source URL" unless snippet.include?("#{config['repository_url']}/tree/#{config['repository_branch']}/src/code/sample.txt")
  selected = render.call("{% code sample.txt clines='1,3' noheader=true noshell=true noout=true %}")
  abort "Wrong line selection" unless selected.include?("\nfirst\nthird\n") && !selected.include?("sample.txt")

  literal = "host: {{ inventory_hostname }}\n{% if enabled %}example{% endif %}\n"
  File.write("#{source}/code/template.yml", literal)
  raw = render.call("{% code template.yml lang=yaml noshell=true noout=true %}")
  abort "Template syntax was evaluated: #{raw}" unless raw.include?("\n#{literal}")

  bare = render.call("{% code sample.txt lang=ini noshell=true noout=true %}")
  quoted = render.call("{% code sample.txt lang='ini' noshell=true noout=true %}")
  abort "Bare language was lost" unless bare == quoted && bare.include?("```ini\n")

  dynamic = render.call("{% assign file = 'sample.txt' %}{% assign syntax = 'ruby' %}" \
                        "{% code {{ file }} lang=syntax title='100% of %s' noshell=true noout=true %}")
  abort "Dynamic snippet options failed" unless dynamic.include?("100% of sample.txt") && dynamic.include?("```ruby\n")

  mixed = render.call("{% code sample.txt cfrom=2 cto=3 clines='1,3,2,3' noshell=true noout=true %}")
  abort "Wrong absolute lines: #{mixed}" unless mixed.include?("(lines #2, 3)") && mixed.include?("\nsecond\nthird\n")
  tail = render.call("{% code sample.txt cfrom=2 noshell=true noout=true %}")
  head = render.call("{% code sample.txt cto=2 noshell=true noout=true %}")
  abort "Open-ended range failed" unless tail == snippet && head.include?("\nfirst\nsecond\n```")

  ["cfrom=0", "cto=4", "cfrom=3 cto=2", "clines='1,x'", "clines='4'", "clines=''", "cfrom=2 clines=1"].each do |bad|
    begin
      render.call("{% code sample.txt #{bad} noshell=true noout=true %}")
      abort "Invalid selection accepted: #{bad}"
    rescue Liquid::ArgumentError => e
      abort "Missing snippet path: #{e}" unless e.message.include?("code/sample.txt")
    end
  end

  Dir.mkdir("#{source}/code/shells")
  Dir.mkdir("#{source}/code/logs")
  File.write("#{source}/code/shells/run.cmd", "run command\n")
  File.write("#{source}/code/logs/run.log", "before\nresult\n")
  commands = render.call("{% code run nosource=true olines=2 %}")
  shell = render.call("{% shell run olines=2 %}")
  output = render.call("{% output run ofrom=2 %}")
  abort "Missing shell or output" unless commands == shell && shell.include?("run command") && shell.end_with?(output)
  abort "Wrong output selection" unless output.include?("\nresult\n") && !output.include?("before")
end
puts "Checked includes, literal snippets, languages, block selection, line numbers and source URLs"

require "./src/_plugins/slides"
deck = Kramdown::Document.new(<<~MD, input: "GFM").to_html
  ## Example

  `Note:`

  Visible paragraph

  Note:

  Speaker text

  ---

  ## Next
MD
sections = Object.new.extend(SlideFilter).deck_sections(deck)
abort "Wrong slide split" unless sections.map { |s| s["heading"] } == ["Example", "Next"]
first = sections.first
abort "Inline code started notes" unless first["body"].include?("<code>Note:</code>") && first["body"].include?("Visible paragraph")
abort "Speaker notes leaked" unless first["notes"].strip == "<p>Speaker text</p>" && !first["body"].include?("Speaker text")
abort "Notes persisted across slides" unless sections.last["notes"].empty?
puts "Checked slide boundaries and speaker notes"

require "./src/_plugins/note_links"
markdown = <<~MD
  Use #lupa and #"lupa lipa", (#inspect&adapt) and #lean.
  Use #concepts. Leave #1, #unknown, C#, /page/#fragment, `#code` and [#existing](/) alone.

      #shell

  Unknown #unknown, #"missing topic", #"1" and `#literal`.
  [#unlinked](/)

MD
html = Kramdown::Document.new(markdown, input: 'GFM').to_html
template = Liquid::Template.parse("{{ html | note_links: '/notes/', tags, categories, '_notes/example.md' }}")
tags = ["lupa", "lupa lipa", "inspect&adapt", "lean", "code", "existing", "shell"].to_h { |tag| [tag, []] }
warnings = StringIO.new
begin
  original_stderr = $stderr
  $stderr = warnings
  result = template.render!("html" => html, "tags" => tags, "categories" => {"concepts" => {}})
ensure
  $stderr = original_stderr
end
expected_warnings = ['#unknown', '#"missing topic"', '#"1"']
actual = warnings.string.lines.map { |line| line[/Warning: _notes\/example.md: (.+) was left as text/, 1] }
abort "Unexpected hashtag warnings: #{warnings.string}" unless actual == expected_warnings
doc = Nokogiri::HTML5.fragment(result)
abort "Lost text around note links: #{result}" unless doc.text.start_with?("Use lupa and lupa lipa, (inspect&adapt) and lean.")
links = doc.css("a.note-tag").map { |link| [link.text, link["href"]] }
expected = [["lupa", "/notes/#lupa"], ["lupa lipa", "/notes/#lupa-lipa"],
            ["inspect&adapt", "/notes/#inspect-adapt"], ["lean", "/notes/#lean"],
            ["concepts", "/notes/#concepts"]]
abort "Unexpected note links: #{result}" unless links == expected && doc.css("a").size == 7
abort "Unknown references must stay literal" unless doc.text.include?("Leave #1, #unknown")
numeric = template.render!("html" => "<p>See #1 and #2.</p>", "tags" => {}, "categories" => {"1" => {}})
abort "Numeric category not linked correctly" unless numeric.include?('href="/notes/#1"') && numeric.include?("and #2.")
puts "Checked inline note tag links"

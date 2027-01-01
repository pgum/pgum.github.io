require_relative "include_absolute"

module Jekyll
  class CodeSnippet < Tags::IncludeAbsoluteTag
    BLOCKS = {
      "code" => %w[code shell output],
      "shell" => %w[shell output],
      "output" => %w[output]
    }.freeze
    SKIP = { "code" => "nosource", "shell" => "noshell", "output" => "noout" }.freeze

    def render(context)
      site = context.registers[:site]
      config = site.config.fetch("code")
      file = render_variable(context)
      validate_file_name(file)
      options = @params ? parse_params(context) : {}

      language = options["lang"] || config.dig("defaults", "lang")

      BLOCKS.fetch(@tag_name).filter_map do |type|
        next if options[SKIP.fetch(type)]

        relative = snippet_path(config, type, file)
        path = locate_include_file(context, relative, site.safe)
        add_include_to_dependency(site, path, context)
        # Source examples can contain Liquid or Ansible expressions. Never render them.
        lines = read_file(path, context).lines(chomp: true)
        body, label = select_lines(lines, options, type[0], relative)
        title = header(config, options, type, file, label, "#{site.config['url-source']}/#{relative}")
        syntax = type == "output" ? "" : language
        "#{title}  ```#{syntax}\n#{body}\n```\n"
      end.join
    end

    private

    def parse_params(context)
      options = super
      # Jekyll resolves bare values as variables. Also accept a literal lang=ini.
      if options.key?("lang") && options["lang"].nil?
        token = @params.scan(VALID_SYNTAX).assoc("lang").last
        options["lang"] = token unless token.include?(".")
      end
      options
    end

    def snippet_path(config, type, file)
      root = config.fetch("dirs").fetch("code")
      return File.join(root, file) if type == "code"

      extension = config.dig("exts", type)
      File.join(root, config.dig("dirs", type).to_s, extension ? "#{file}.#{extension}" : file)
    end

    def select_lines(lines, options, prefix, path)
      from, to, list = %w[from to lines].map { |key| "#{prefix}#{key}" }
      return [lines.join("\n"), nil] unless [from, to, list].any? { |key| options.key?(key) }

      start = parse_line_number(options.fetch(from, 1), lines.size, path)
      finish = parse_line_number(options.fetch(to, lines.size), lines.size, path)
      raise Liquid::ArgumentError, "#{path}: #{from} exceeds #{to}" if start > finish

      if options.key?(list)
        # Intersect in original file coordinates, keeping source order and numbering.
        numbers = options[list].to_s.split(",", -1).map { |n| parse_line_number(n, lines.size, path) }
        numbers = numbers.select { |n| n.between?(start, finish) }.uniq.sort
        raise Liquid::ArgumentError, "#{path}: no lines selected by #{list}" if numbers.empty?

        [numbers.map { |n| lines[n - 1] }.join("\n"), numbers.join(", ")]
      else
        label = start == finish ? start.to_s : "#{start} - ##{finish}"
        [lines[(start - 1)...finish].join("\n"), label]
      end
    end

    def parse_line_number(value, size, path)
      number = Integer(value.to_s.strip, 10, exception: false)
      return number if number&.between?(1, size)

      raise Liquid::ArgumentError, "#{path}: expected a line number in 1..#{size}, got #{value.inspect}"
    end

    def header(config, options, type, file, label, url)
      return "" if type == "code" && options["noheader"]

      settings = config.fetch("header")
      title = options["title"] if type == @tag_name
      name = (title || config.fetch("labels").fetch(type)).gsub("%s") { file }
      name = "[#{name}](#{url})" if type == "code" && settings["link_source"] && !options["nolink"]
      parts = []
      if settings["use_icons"]
        parts << %(<i class="fa-solid #{config.dig('icons', type)}" aria-hidden="true"></i>)
      end
      parts << name
      parts << "(lines ##{label})" if label && settings["show_lines"] && !options["nolines"]
      "\n**#{parts.join(' ')}**\n\n"
    end
  end
end

Jekyll::CodeSnippet::BLOCKS.each_key { |name| Liquid::Template.register_tag(name, Jekyll::CodeSnippet) }

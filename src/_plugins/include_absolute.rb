module Jekyll
  module Tags
    # Keep Jekyll's parameter parsing, dependency tracking and Liquid rendering.
    class IncludeAbsoluteTag < IncludeTag
      def tag_includes_dirs(context)
        [context.registers[:site].source]
      end

      def render_variable(context)
        (super || @file.to_s).sub(/\A(['"])(.*)\1\z/, '\2')
      end

      # This tag also supports source-relative paths with parent directories.
      def validate_file_name(file)
        return if file.match?(%r{\A[\w/.-]+\z})

        raise ArgumentError, "Invalid file name #{file.inspect}. Expected #{syntax_example}"
      end
    end
  end
end

Liquid::Template.register_tag("include_absolute", Jekyll::Tags::IncludeAbsoluteTag)

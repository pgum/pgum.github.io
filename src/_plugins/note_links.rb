require "nokogiri"
require "set"

module NoteLinks
  # Kramdown can turn straight quotes into typographic quotes.
  TAG = /(?:\A|(?<=[\s(\[{]))#(?:"([^"\n]*)"|[“”]([^”\n]*)”|([\p{L}\p{N}]+(?:[-_&][\p{L}\p{N}]+)*))/

  def note_links(html, notes_url, tags, categories, source)
    return html unless html.include?("#")

    # Use the same slugs as the Notes dropdown and the category links.
    destinations = tags.keys.to_set { |tag| Jekyll::Utils.slugify(tag) }
    destinations.merge(categories.keys.map(&:to_s))
    unresolved = Set.new
    fragment = Nokogiri::HTML5.fragment(html)
    fragment.xpath('.//text()[contains(., "#")]').each do |node|
      next if node.ancestors.any? { |element| %w[a code pre kbd samp script style textarea].include?(element.name) }

      text = node.text
      offset = 0
      text.scan(TAG) do |parts|
        match = Regexp.last_match
        label = parts.compact.first.strip
        slug = Jekyll::Utils.slugify(label)
        if slug.empty? || !destinations.include?(slug)
          quoted = parts.last.nil?
          # Numbered references are common in prose. Quotes signal an explicit tag.
          if quoted || !label.match?(/\A\d+\z/)
            unresolved << (quoted ? %Q(#"#{label}") : "##{label}")
          end
          next
        end

        link = Nokogiri::XML::Node.new("a", node.document)
        link["href"] = "#{notes_url}##{slug}"
        link["class"] = "note-tag"
        link.content = label
        node.add_previous_sibling(link)
        link.add_previous_sibling(Nokogiri::XML::Text.new(text[offset...match.begin(0)], node.document))
        offset = match.end(0)
      end
      node.content = text[offset..] if offset.positive?
    end
    unresolved.each do |reference|
      warn "Warning: #{source}: #{reference} was left as text (no matching Notes tag or category)."
    end
    fragment.to_html
  end
end

Liquid::Template.register_filter(NoteLinks)

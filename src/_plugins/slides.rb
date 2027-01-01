require "nokogiri"

module SlideFilter
  SPEAKER_NOTES_DELIMITER = "Note:"

  # Split Jekyll's rendered Markdown only at top-level rules. An example in
  # a code block or a nested list must not start a new slide.
  def deck_sections(html)
    sections = []
    slide = nil
    target = "body"
    Nokogiri::HTML5.fragment(html).children.each do |node|
      next if node.comment?
      if node.name == "hr"
        slide = nil
        target = "body"
        next
      end
      next if !slide && node.text? && node.text.strip.empty?

      slide ||= begin
        sections << { "body" => +"", "notes" => +"", "heading" => nil }
        sections.last
      end
      if node.name == "p" && node.element_children.empty? && node.text.strip == SPEAKER_NOTES_DELIMITER
        target = "notes"
        next
      end
      if target == "body" && node.name.match?(/\Ah[1-6]\z/)
        slide["heading"] ||= node.text.strip
      end
      slide[target] << node.to_html
    end
    sections
  end
end

Liquid::Template.register_filter(SlideFilter)

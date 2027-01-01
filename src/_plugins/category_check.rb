Jekyll::Hooks.register :site, :post_read do |site|
  registered = site.data.fetch("categories")
  items = site.collections.fetch("notes").docs + site.collections.fetch("slides").docs
  used = items.map { |item| item.data["category"] }
  site.data["active_categories"] = registered.select { |key, _| used.include?(key) }

  (site.pages + site.documents).each do |page|
    categories = Array(page.data["category"]) + Array(page.data["categories"])
    categories.uniq.each do |category|
      next if registered.key?(category)

      warn "Warning: #{page.relative_path}: unknown category #{category.inspect}. Add it to src/_data/categories.yml."
    end
  end
end

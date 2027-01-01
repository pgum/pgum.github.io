require "ipaddr"
require "net/http"
require "nokogiri"
require "set"
require "timeout"

class LinkChecker
  def initialize(pages, origin, categories, tags)
    @pages, @origin = pages, URI(origin)
    @categories, @tags = categories, tags
    @external = Hash.new { |hash, url| hash[url] = Set.new }
    @warnings = Set.new
  end

  def check(online: true)
    @pages.each do |path, doc|
      doc.css("a[href], img[src], script[src], link[href]").each do |node|
        check_link(path, node["href"] || node["src"])
      end
    end
    check_external if online
    @warnings.sort.each { |message| yield message }
    "Links: #{@pages.size} pages, #{@external.size} external URLs (#{online ? 'checked' : 'skipped'}), #{@warnings.size} warnings"
  end

  private

  def check_link(path, href)
    return if href.match?(/\A(?!https?:)[a-z][a-z0-9+.-]*:/i)
    url = URI.join(@origin + path, href)
    unless url.host == @origin.host
      url.fragment = nil
      @external[url.to_s] << path
      return
    end

    target = URI::DEFAULT_PARSER.unescape(url.path).sub(%r{/index\.html\z}, "/")
    target += "/" if @pages.key?(target + "/")
    file = File.expand_path(target.delete_prefix("/"), "_site")
    file = File.join(file, "index.html") if File.directory?(file)
    unless file.start_with?(File.expand_path("_site") + "/") && File.file?(file)
      @warnings << "#{path} -> #{href} (missing file or page)"
      return
    end

    fragment = URI::DEFAULT_PARSER.unescape(url.fragment.to_s)
    doc = @pages[target]
    return if fragment.empty? || !doc
    return if target == "/notes/" && notes_filter?(fragment)
    return if fragment.match?(%r{\A/\d+\z}) && fragment[1..].to_i < doc.css(".slides > section").size
    return if doc.at_xpath("//*[@id=$id or @name=$id]", nil, id: fragment)
    @warnings << "#{path} -> #{href} (missing anchor)"
  rescue URI::Error, ArgumentError
    @warnings << "#{path} -> #{href.inspect} (invalid URL)"
  end

  def notes_filter?(fragment)
    first, second = fragment.split("#", 2)
    return @categories.include?(first) && @tags.include?(second) if second
    @categories.include?(first) || @tags.include?(first)
  end

  def check_external
    jobs = Queue.new
    @external.each_key { |url| jobs << url }
    jobs.close
    results = Queue.new
    Array.new(4) do
      Thread.new do
        while (url = jobs.pop)
          reason = probe(URI(url))
          results << "#{@external[url].to_a.sort.join(', ')} -> #{url} (#{reason})" if reason
        end
      end
    end.each(&:value)
    @warnings << results.pop until results.empty?
  end

  def fetch(url)
    # Pin the checked public address on every hop, including redirects.
    ip = Addrinfo.getaddrinfo(url.hostname, nil, :INET, :STREAM).first.ip_address
    address = IPAddr.new(ip)
    return nil if address.private? || address.loopback? || address.link_local? ||
      %w[0.0.0.0/8 100.64.0.0/10 224.0.0.0/3].any? { |range| IPAddr.new(range).include?(address) }

    http = Net::HTTP.new(url.hostname, url.port, nil)
    http.ipaddr = ip
    http.use_ssl = url.scheme == "https"
    http.open_timeout = http.read_timeout = 4
    http.max_retries = 0
    # A normal GET avoids false negatives from servers that reject HEAD.
    # Return after the headers rather than downloading the response body.
    http.start do |client|
      client.request_get(url.request_uri, "User-Agent" => "SiteLinkCheck/1.0") { |headers| break headers }
    end
  end

  def probe(url)
    Timeout.timeout(10) do
      6.times do
        return "unverified: unsupported destination" unless url.is_a?(URI::HTTP) && url.host && !url.userinfo && url.port == url.default_port
        response = fetch(url)
        return "unverified: non-public address" unless response
        case response
        when Net::HTTPSuccess then return nil
        when Net::HTTPRedirection
          return "redirect without destination" unless response["location"]
          url = URI.join(url, response["location"])
        when Net::HTTPNotFound, Net::HTTPGone then return "broken: HTTP #{response.code}"
        else return "unverified: HTTP #{response.code}"
        end
      end
      "too many redirects"
    end
  rescue SocketError, IOError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError,
         Net::HTTPBadResponse, Net::ProtocolError, URI::Error, ArgumentError => error
    "unverified: #{error.class}"
  end
end

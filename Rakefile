%w[build clean serve].each do |command|
  desc "Run Jekyll #{command} against the site in src/"
  task command do
    args = ["--source", "src", "--destination", "_site"]
    args << "--disable-disk-cache" unless command == "clean"
    sh "bundle", "exec", "jekyll", command, *args
  end
end

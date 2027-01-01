FROM ruby:3.3
WORKDIR /site
COPY Gemfile Gemfile.lock ./
ENV BUNDLE_FROZEN=true
RUN gem install bundler -v 2.5.7 --no-document && bundle _2.5.7_ install

#!/usr/bin/env ruby
# Print the OpenMoji flag code for an ISO 3166-1 alpha-2 country code.
# Usage: ruby flag_code.rb DE   -> 1F1E9-1F1EA
# Flag emoji are two "regional indicator" letters starting at U+1F1E6 for "A".
code = ARGV[0].to_s.strip.upcase
abort "usage: flag_code.rb <two-letter ISO country code, e.g. DE, GB, US>" unless code =~ /\A[A-Z]{2}\z/
flag = code.chars.map { |c| format("%X", 0x1F1E6 + c.ord - "A".ord) }.join("-")
root = File.expand_path("../../../..", __dir__)
svg = File.join(root, "static/img/flags/#{flag}.svg")
puts flag
warn "warning: #{svg} does not exist, so the site would show a broken image" unless File.exist?(svg)

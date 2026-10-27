#!/usr/bin/env ruby
# Validate entries in _data/conferences.yml.
# Usage: ruby validate.rb [id ...]   (no ids = check every entry)
#        ruby validate.rb --gaps      (list upcoming entries with placeholder or missing info)
#        ruby validate.rb --editions  (list tracked venues and the next edition to look for)
# Exits non-zero if any error is found. Warnings don't fail the run.
require "yaml"
require "date"

root = File.expand_path("../../../..", __dir__)
data_dir = File.join(root, "_data")

begin
  confs = YAML.load_file(File.join(data_dir, "conferences.yml"))
rescue Psych::SyntaxError => e
  abort "ERROR: conferences.yml is not valid YAML: #{e.message}"
end
subs = YAML.load_file(File.join(data_dir, "types.yml")).map { |t| t["sub"] }
cats = YAML.load_file(File.join(data_dir, "categories.yml")).map { |c| c["cat"] }

REQUIRED = {
  "conference"   => %w[title year id name link deadline timezone start date place cat sub],
  "specialissue" => %w[title year id name link deadline timezone start cat sub],
}
DATE_RE = /\A\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\z/
ZONEINFO = "/usr/share/zoneinfo"

def parse_time(v)
  DateTime.strptime(v, "%Y-%m-%d %H:%M:%S")
rescue ArgumentError
  nil
end

if ARGV.first == "--gaps"
  today = Date.today.strftime("%Y-%m-%d")
  upcoming = confs.select { |c| c["start"].to_s >= today || c["deadline"].to_s == "TBA" }
  found = 0
  upcoming.each do |c|
    gaps = []
    gaps << "deadline TBA" if c["deadline"] == "TBA"
    gaps << "abstract deadline TBA" if c["abstract_deadline"] == "TBA"
    gaps << "date TBD" if c["date"].to_s =~ /TBD|TBA/i
    gaps << "place TBD" if c["place"].to_s =~ /TBD|TBA/i
    gaps << "no flag" if c["cat"] == "conference" && !c["flag"] && c["place"].to_s !~ /online/i
    gaps << "placeholder note" if c["note"].to_s =~ /to be confirmed|placeholder|TBC|TBD|tentative/i
    gaps << "deadline passed" if c["deadline"].to_s =~ DATE_RE && c["deadline"][0, 10] < today && gaps.any?
    next if gaps.empty?
    found += 1
    puts "#{c['id']}: #{gaps.join(', ')}  (#{c['link']})"
  end
  puts "#{found} of #{upcoming.size} upcoming entries have gaps"
  exit 0
end

if ARGV.first == "--editions"
  # Venues are grouped by id stem (facct2027 -> facct, icwsm2027-r1 -> icwsm, ic2s2-2026 -> ic2s2).
  # Renamed series are merged so the old name isn't reported as dormant.
  aliases = { "ewaf" => "ecaf", "www" => "thewebconf" }
  today = Date.today.strftime("%Y-%m-%d")
  groups = confs.select { |c| c["cat"] == "conference" }.group_by do |c|
    m = c["id"].to_s.match(/\A(.+?)-?(\d{4}|\d{2})(-r\d+)?\z/)
    stem = m ? m[1] : c["title"].to_s.downcase
    aliases.fetch(stem, stem)
  end
  rows = groups.map do |stem, es|
    latest_year = es.map { |e| e["year"].to_i }.max
    latest = es.select { |e| e["year"].to_i == latest_year }
    last_deadline = latest.map { |e| e["deadline"].to_s }.reject { |d| d == "TBA" }.max.to_s
    status =
      if latest_year < Date.today.year - 1 then "dormant"
      elsif last_deadline != "" && last_deadline[0, 10] < today then "due"
      else "upcoming"
      end
    { stem: stem, title: latest.first["title"].sub(/ \(.*\)\z/, ""), year: latest_year, next: latest_year + 1,
      deadline: last_deadline, link: latest.first["link"], id: latest.first["id"], status: status }
  end
  { "due" => "Latest tracked deadline has passed, so look for the next edition:",
    "upcoming" => "Latest tracked deadline is still ahead (next edition is usually not announced yet):",
    "dormant" => "Not tracked for two or more years (ask the user before reviving):" }.each do |st, heading|
    group = rows.select { |r| r[:status] == st }.sort_by { |r| r[:deadline] }
    next if group.empty?
    puts heading
    group.each do |r|
      if st == "dormant"
        puts "  #{r[:title]}  (last tracked #{r[:year]}: #{r[:id]}, #{r[:link]})"
      else
        puts "  #{r[:title]} #{r[:next]}  (latest: #{r[:id]}, deadline #{r[:deadline][0, 10]}, #{r[:link]})"
      end
    end
    puts
  end
  exit 0
end

wanted = ARGV
ids = confs.map { |c| c["id"] }
(wanted - ids).each { |id| puts "ERROR: no entry with id '#{id}'" }
errors = (wanted - ids).size
warnings = 0

dups = ids.tally.select { |_, n| n > 1 }.keys
dups.each { |id| puts "ERROR: id '#{id}' is used more than once"; errors += 1 } if wanted.empty? || (dups & wanted).any?

confs.each do |c|
  next unless wanted.empty? || wanted.include?(c["id"])
  label = c["id"] || c["title"] || "(entry without id)"
  err = ->(msg) { puts "ERROR   #{label}: #{msg}"; errors += 1 }
  warn_ = ->(msg) { puts "warning #{label}: #{msg}"; warnings += 1 }

  cat = c["cat"]
  err.("cat '#{cat}' is not one of #{cats.join(', ')}") unless cats.include?(cat)
  (REQUIRED[cat] || REQUIRED["conference"]).each do |f|
    err.("missing field '#{f}'") if c[f].nil? || c[f].to_s.strip.empty?
  end

  %w[deadline abstract_deadline start].each do |f|
    v = c[f]
    next if v.nil?
    unless v.is_a?(String)
      err.("#{f} must be a quoted string like '2027-01-15 23:59:00', got #{v.inspect}")
      next
    end
    next if v == "TBA" && f != "start"
    err.("#{f} '#{v}' must look like 'YYYY-MM-DD HH:MM:SS'#{f == 'start' ? '' : ' or be TBA'}") unless v =~ DATE_RE && parse_time(v)
  end

  dl, ab, st = %w[deadline abstract_deadline start].map { |f| c[f].is_a?(String) && c[f] =~ DATE_RE ? parse_time(c[f]) : nil }
  err.("abstract_deadline is after deadline") if ab && dl && ab > dl
  err.("deadline is after the conference start") if cat == "conference" && dl && st && dl > st
  if cat == "conference" && st && c["year"].is_a?(Integer) && st.year != c["year"]
    warn_.("year #{c['year']} differs from the start date's year #{st.year}; year should be the year the conference takes place")
  end
  if cat == "specialissue" && c["start"] != c["deadline"]
    warn_.("special issues normally have start equal to deadline")
  end
  warn_.("year should be a number, not #{c['year'].inspect}") unless c["year"].is_a?(Integer)
  if ab && !c["note"].to_s.downcase.include?("abstract")
    warn_.("has abstract_deadline but the note doesn't mention it")
  end

  tz = c["timezone"].to_s
  unless tz =~ /\AUTC([+-]\d{1,2})?\z/
    if !tz.include?("/")
      err.("timezone '#{tz}' must be UTC, UTC+N/UTC-N or an IANA name like America/New_York (AoE is UTC-12)")
    elsif Dir.exist?(ZONEINFO) && !File.exist?(File.join(ZONEINFO, tz))
      err.("timezone '#{tz}' is not a known IANA zone")
    end
  end

  s = c["sub"]
  list = s.is_a?(Array) ? s : [s]
  bad = list.compact.map(&:to_s) - subs
  err.("unknown area code(s) #{bad.join(', ')}; allowed: #{subs.join(', ')}") if bad.any?

  if c["flag"]
    svg = File.join(root, "static/img/flags/#{c['flag']}.svg")
    err.("flag '#{c['flag']}' has no file static/img/flags/#{c['flag']}.svg") unless File.exist?(svg)
  elsif cat == "conference" && c["place"].to_s !~ /online|tbd|tba/i
    warn_.("in-person conference without a flag")
  end

  if c["note"] && !c["note"].start_with?("<b>NOTE</b>: ")
    warn_.("note should start with '<b>NOTE</b>: '")
  end
  if c["id"] && c["id"] != c["id"].downcase
    err.("id should be lowercase")
  end
end

checked = wanted.empty? ? confs.size : wanted.size
puts "#{checked} entr#{checked == 1 ? 'y' : 'ies'} checked: #{errors} error(s), #{warnings} warning(s)"
exit(errors.zero? ? 0 : 1)

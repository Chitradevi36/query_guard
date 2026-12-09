# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

MARKER = "<!-- queryguard:report -->"
DEFAULT_REPORT_PATH = "report.json"

def abort_with(message)
  $stderr.puts(message)
  exit 1
end

def deep_fetch(hash, *keys)
  keys.reduce(hash) { |acc, key| acc.is_a?(Hash) ? acc[key] : nil }
end

def symbolize_severity(sev)
  case sev.to_s.downcase
  when "critical" then :critical
  when "error" then :error
  when "warn", "warning" then :warn
  when "info" then :info
  else :info
  end
end

def severity_weight(sev)
  case symbolize_severity(sev)
  when :critical then 0
  when :error then 1
  when :warn then 2
  else 3
  end
end

def github_api_request(method:, path:, token:, body: nil, query: nil)
  uri = URI("https://api.github.com#{path}")
  uri.query = URI.encode_www_form(query) if query && !query.empty?

  http = Net::HTTP.new(uri.host, uri.port)
  http.use_ssl = true

  req = Net::HTTP.const_get(method.to_s.capitalize).new(uri)
  req["Authorization"] = "Bearer #{token}"
  req["Accept"] = "application/vnd.github+json"
  req["User-Agent"] = "queryguard-ci"

  if body
    req["Content-Type"] = "application/json"
    req.body = JSON.generate(body)
  end

  res = http.request(req)

  parsed = nil
  if res.body && !res.body.strip.empty?
    parsed = JSON.parse(res.body) rescue nil
  end

  [res, parsed]
end

def pr_number_from_event(event_path)
  return nil unless event_path && File.exist?(event_path)

  payload = JSON.parse(File.read(event_path))
  pr = payload["pull_request"]
  return pr["number"] if pr && pr["number"]
  payload["number"]
rescue JSON::ParserError
  nil
end

def extract_findings_and_summary(report)
  if report.is_a?(Array)
    findings = report
    summary = { "total_findings" => findings.length }
    return [findings, summary]
  end

  findings = report["findings"] || report[:findings] || []
  summary = report["summary"] || report[:summary] || { "total_findings" => findings.length }
  [findings, summary]
end

def file_link(repo:, sha:, file_path:, line_number: nil)
  return file_path.to_s if repo.to_s.empty? || sha.to_s.empty? || file_path.to_s.empty?

  anchor = line_number ? "#L#{line_number}" : ""
  "https://github.com/#{repo}/blob/#{sha}/#{file_path}#{anchor}"
end

def format_markdown(report_path:, report:, repo:, sha:)
  findings, summary = extract_findings_and_summary(report)

  by_sev = deep_fetch(summary, "by_severity") || deep_fetch(summary, :by_severity) || {}
  total = summary["total_findings"] || summary[:total_findings] || findings.length

  critical = by_sev["critical"] || by_sev[:critical] || 0
  error = by_sev["error"] || by_sev[:error] || 0
  warn = by_sev["warn"] || by_sev[:warn] || 0
  info = by_sev["info"] || by_sev[:info] || 0

  files_with_findings = summary["files_with_findings"] || summary[:files_with_findings]

  status_emoji = (critical.to_i + error.to_i) > 0 ? "❌" : "✅"
  title = "#{status_emoji} QueryGuard report"

  lines = []
  lines << MARKER
  lines << "## #{title}"
  lines << ""
  lines << "**Summary**"
  lines << "- Total findings: **#{total}**"
  lines << "- Critical/Error/Warn/Info: **#{critical}** / **#{error}** / **#{warn}** / **#{info}**"
  lines << "- Files with findings: **#{files_with_findings}**" if files_with_findings
  lines << "- Report file: `#{report_path}`"
  lines << ""

  if findings.nil? || findings.empty?
    lines << "No findings."
    return lines.join("\n")
  end

  normalized = findings.map do |f|
    h = f.is_a?(Hash) ? f : {}
    {
      "severity" => h["severity"] || h[:severity],
      "analyzer" => h["analyzer"] || h[:analyzer] || h["analyzer_name"] || h[:analyzer_name],
      "rule" => h["rule"] || h[:rule] || h["rule_name"] || h[:rule_name],
      "title" => h["title"] || h[:title] || h["message"] || h[:message],
      "file_path" => h["file_path"] || h[:file_path],
      "line_number" => h["line_number"] || h[:line_number]
    }
  end

  normalized.sort_by! do |f|
    [severity_weight(f["severity"]), f["file_path"].to_s, f["line_number"].to_i, f["analyzer"].to_s, f["rule"].to_s]
  end

  top = normalized.first(20)

  lines << "**Findings (top #{top.length} of #{normalized.length})**"
  lines << ""
  lines << "| Severity | Analyzer | Rule | Location | Title |"
  lines << "| --- | --- | --- | --- | --- |"

  top.each do |f|
    sev = f["severity"].to_s
    analyzer = f["analyzer"].to_s
    rule = f["rule"].to_s
    file_path = f["file_path"].to_s
    line_number = f["line_number"]

    location_text = file_path.empty? ? "(unknown)" : file_path
    if !file_path.empty? && repo && sha
      url = file_link(repo: repo, sha: sha, file_path: file_path, line_number: line_number)
      location_text = "[#{file_path}#{line_number ? ":#{line_number}" : ""}](#{url})"
    elsif !file_path.empty? && line_number
      location_text = "#{file_path}:#{line_number}"
    end

    title_text = (f["title"] || "").to_s.gsub("\n", " ")
    title_text = "(no title)" if title_text.strip.empty?
    title_text = title_text[0, 140] + "…" if title_text.length > 140

    lines << "| #{sev} | #{analyzer} | #{rule} | #{location_text} | #{title_text} |"
  end

  lines.join("\n")
end

def find_existing_comment(owner:, repo_name:, pr_number:, token:)
  page = 1
  while page <= 10
    res, data = github_api_request(
      method: :get,
      path: "/repos/#{owner}/#{repo_name}/issues/#{pr_number}/comments",
      token: token,
      query: { per_page: 100, page: page }
    )

    return nil unless res.is_a?(Net::HTTPSuccess)
    comments = data.is_a?(Array) ? data : []

    found = comments.find { |c| c.is_a?(Hash) && c["body"].to_s.include?(MARKER) }
    return found if found

    break if comments.length < 100
    page += 1
  end

  nil
end

def main
  dry_run = ENV["DRY_RUN"].to_s == "1"

  report_path = ENV["QUERYGUARD_REPORT"].to_s
  report_path = DEFAULT_REPORT_PATH if report_path.empty?

  report = nil
  if File.exist?(report_path)
    report = JSON.parse(File.read(report_path))
  end

  if dry_run
    repo = ENV["GITHUB_REPOSITORY"].to_s
    sha = ENV["GITHUB_SHA"].to_s
    if report
      puts format_markdown(report_path: report_path, report: report, repo: repo, sha: sha)
    else
      puts([MARKER, "## ⚠️ QueryGuard report", "", "Report file not found: `#{report_path}`."].join("\n"))
    end
    return
  end

  token = ENV["GITHUB_TOKEN"].to_s
  abort_with("GITHUB_TOKEN is missing") if token.empty?

  repo = ENV["GITHUB_REPOSITORY"].to_s
  abort_with("GITHUB_REPOSITORY is missing") if repo.empty?
  owner, repo_name = repo.split("/", 2)
  abort_with("Invalid GITHUB_REPOSITORY: #{repo}") if owner.to_s.empty? || repo_name.to_s.empty?

  pr_number = pr_number_from_event(ENV["GITHUB_EVENT_PATH"])
  abort_with("Could not determine PR number from GITHUB_EVENT_PATH") if pr_number.nil?

  sha = ENV["GITHUB_SHA"].to_s

  body = if report
    format_markdown(report_path: report_path, report: report, repo: repo, sha: sha)
  else
    [
      MARKER,
      "## ⚠️ QueryGuard report",
      "",
      "Report file not found: `#{report_path}`.",
      "",
      "This usually means the `queryguard analyze --format json > #{report_path}` step failed before producing output."
    ].join("\n")
  end

  existing = find_existing_comment(owner: owner, repo_name: repo_name, pr_number: pr_number, token: token)
  if existing && existing["id"]
    res, _ = github_api_request(
      method: :patch,
      path: "/repos/#{owner}/#{repo_name}/issues/comments/#{existing['id']}",
      token: token,
      body: { body: body }
    )
    abort_with("Failed to update PR comment (status #{res.code})") unless res.is_a?(Net::HTTPSuccess)
  else
    res, _ = github_api_request(
      method: :post,
      path: "/repos/#{owner}/#{repo_name}/issues/#{pr_number}/comments",
      token: token,
      body: { body: body }
    )
    abort_with("Failed to create PR comment (status #{res.code})") unless res.is_a?(Net::HTTPSuccess)
  end
end

main if __FILE__ == $PROGRAM_NAME

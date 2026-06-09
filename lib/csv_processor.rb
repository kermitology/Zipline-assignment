require "csv"
require_relative "matcher"
require_relative "grouper"

# CsvProcessor orchestrates the full pipeline:
#   1. Read the input CSV
#   2. Determine match pairs using the given matching type
#   3. Assign group IDs via union-find
#   4. Write the original rows with the group ID prepended
class CsvProcessor
  def initialize(file_path, matching_type)
    @file_path     = file_path
    @matching_type = matching_type
  end

  # Runs the pipeline and writes results to +output+ (defaults to $stdout).
  # Returns the number of rows processed (after rejecting incomplete records).
  def process(output: $stdout, error: $stderr)
    rows, headers = read_csv
    rows, rejected_count = reject_incomplete(rows, headers, error)

    matcher = Matcher.new(@matching_type)
    pairs   = matcher.pairs(rows)

    grouper = Grouper.new(rows.size)
    pairs.each { |a, b| grouper.union(a, b) }
    group_ids = grouper.group_ids

    write_csv(output, headers, rows, group_ids)

    error.puts "Rejected #{rejected_count} incomplete row(s)." if rejected_count > 0
    rows.size
  end

  private

  OPTIONAL_FIELDS = %w[Email2 Phone2 Zip].freeze

  def reject_incomplete(rows, headers, error)
    required = headers.reject { |h| OPTIONAL_FIELDS.include?(h) }
    valid    = []
    rejected = 0

    rows.each_with_index do |row, i|
      missing = required.select { |h| row[h].nil? || row[h].to_s.strip.empty? }
      if missing.empty?
        valid << row
      else
        error.puts "Row #{i + 2} rejected (missing: #{missing.join(', ')}): #{row.values.inspect}"
        rejected += 1
      end
    end

    [valid, rejected]
  end

  def read_csv
    table = CSV.read(@file_path, headers: true, encoding: "utf-8")
    rows = table.map(&:to_h)
    headers = table.headers
    [rows, headers]
  rescue CSV::MalformedCSVError => e
    raise "Failed to parse '#{@file_path}': #{e.message}"
  rescue Errno::ENOENT
    raise "File not found: '#{@file_path}'"
  end

  def write_csv(output, headers, rows, group_ids)
    csv_output = CSV.new(output)
    csv_output << ["id", "linked_id"] + headers

    # For each union-find group, find the lowest sequential row id (1-based)
    # among all members — that becomes the shared linked_id.
    group_min_id = {}
    rows.each_index do |i|
      group = group_ids[i]
      row_id = i + 1
      group_min_id[group] = [group_min_id.fetch(group, row_id), row_id].min
    end

    rows.each_with_index do |row, i|
      row_id   = i + 1
      linked   = group_min_id[group_ids[i]]
      csv_output << [row_id, linked] + headers.map { |h| row[h] }
    end
  end
end

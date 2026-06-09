require "spec_helper"
require "tempfile"
require "stringio"

RSpec.describe CsvProcessor do
  def write_csv(path, headers, *rows)
    CSV.open(path, "w") do |csv|
      csv << headers
      rows.each { |r| csv << r }
    end
  end

  def capture_output(file_path, matching_type)
    output = StringIO.new
    CsvProcessor.new(file_path, matching_type).process(output: output)
    output.string
  end

  def parsed_output(file_path, matching_type)
    csv_string = capture_output(file_path, matching_type)
    CSV.parse(csv_string, headers: true)
  end

  describe "same_email matching" do
    it "groups rows with matching email1 and name together" do
      Tempfile.create(["input", ".csv"]) do |f|
        write_csv(f.path,
          %w[FirstName LastName Email1 Phone1 Zip],
          ["John", "Smith", "john@home.com", "5551234567", "94105"],
          ["John", "Smith", "john@home.com", "5559999999", "94105"],
          ["Jane", "Doe",   "jane@home.com", "5551234567", "94109"]
        )

        result = parsed_output(f.path, "same_email")
        ids = result.map { |r| r["id"] }

        expect(ids[0]).to eq(ids[1])   # John Smith rows grouped together
        expect(ids[2]).not_to eq(ids[0]) # Jane Doe is separate
      end
    end

    it "prepends an id column" do
      Tempfile.create(["input", ".csv"]) do |f|
        write_csv(f.path,
          %w[FirstName LastName Email1],
          ["John", "Smith", "john@home.com"]
        )

        result = parsed_output(f.path, "same_email")
        expect(result.headers.first).to eq("id")
      end
    end
  end

  describe "same_phone matching" do
    it "groups rows with matching phone1 and name together" do
      Tempfile.create(["input", ".csv"]) do |f|
        write_csv(f.path,
          %w[FirstName LastName Phone1 Email1],
          ["John", "Smith", "(555) 123-4567", "a@example.com"],
          ["John", "Smith", "555.123.4567",   "b@example.com"],
          ["Jane", "Doe",   "(555) 123-4567", "c@example.com"]
        )

        result = parsed_output(f.path, "same_phone")
        ids = result.map { |r| r["id"] }

        expect(ids[0]).to eq(ids[1])     # same normalised phone + same name
        expect(ids[2]).not_to eq(ids[0]) # different name
      end
    end
  end

  describe "same_email_or_phone matching" do
    it "groups transitively: A-B by email, B-C by phone" do
      Tempfile.create(["input", ".csv"]) do |f|
        write_csv(f.path,
          %w[FirstName LastName Email1 Phone1],
          ["John", "Smith", "j@example.com", "1111111111"],
          ["John", "Smith", "j@example.com", "2222222222"],
          ["John", "Smith", "other@example.com", "2222222222"]
        )

        result = parsed_output(f.path, "same_email_or_phone")
        ids = result.map { |r| r["id"] }

        expect(ids[0]).to eq(ids[1])
        expect(ids[1]).to eq(ids[2])
      end
    end
  end

  describe "error handling" do
    it "raises for a missing file" do
      expect {
        CsvProcessor.new("nonexistent.csv", "same_email").process
      }.to raise_error(RuntimeError, /File not found/)
    end

    it "raises for an invalid matching type" do
      Tempfile.create(["input", ".csv"]) do |f|
        write_csv(f.path, %w[FirstName LastName Email1], ["John", "Smith", "j@example.com"])
        expect {
          CsvProcessor.new(f.path, "same_fax").process
        }.to raise_error(ArgumentError, /Unknown matching type/)
      end
    end
  end

  describe "with real input files" do
    let(:input1) { "/mnt/user-data/uploads/1781019986536_input1.csv" }
    let(:input2) { "/mnt/user-data/uploads/1781019986536_input2.csv" }
    let(:input3) { "/mnt/user-data/uploads/1781019986537_input3.csv" }

    %w[same_email same_phone same_email_or_phone].each do |type|
      it "processes input1 with #{type} without error" do
        output = StringIO.new
        count = CsvProcessor.new(input1, type).process(output: output)
        result = CSV.parse(output.string, headers: true)
        expect(result.headers.first).to eq("id")
        expect(result.size).to eq(count)
      end

      it "processes input2 with #{type} without error" do
        output = StringIO.new
        count = CsvProcessor.new(input2, type).process(output: output)
        result = CSV.parse(output.string, headers: true)
        expect(result.headers.first).to eq("id")
        expect(result.size).to eq(count)
      end

      it "processes input3 with #{type} without error" do
        output = StringIO.new
        count = CsvProcessor.new(input3, type).process(output: output)
        result = CSV.parse(output.string, headers: true)
        expect(result.headers.first).to eq("id")
        expect(result.size).to eq(count)
      end
    end
  end
end

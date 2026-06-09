require "spec_helper"

RSpec.describe Matcher do
  # Helper: build a simple row hash
  def row(first:, last:, email1: nil, email2: nil, phone1: nil, phone2: nil)
    {
      "FirstName" => first,
      "LastName"  => last,
      "Email1"    => email1,
      "Email2"    => email2,
      "Phone1"    => phone1,
      "Phone2"    => phone2
    }
  end

  describe "validation" do
    it "raises on an unknown matching type" do
      expect { Matcher.new("same_fax") }.to raise_error(ArgumentError, /Unknown matching type/)
    end
  end

  describe "same_email" do
    let(:matcher) { Matcher.new(:same_email) }

    it "links two rows with the same email1 and same name" do
      rows = [
        row(first: "John", last: "Smith", email1: "john@example.com"),
        row(first: "John", last: "Smith", email1: "john@example.com")
      ]
      expect(matcher.pairs(rows)).to include([0, 1])
    end

    it "does not link rows with same email but different names" do
      rows = [
        row(first: "John", last: "Smith", email1: "shared@example.com"),
        row(first: "Jane", last: "Doe",   email1: "shared@example.com")
      ]
      expect(matcher.pairs(rows)).to be_empty
    end

    it "does not link rows with same name but different emails" do
      rows = [
        row(first: "John", last: "Smith", email1: "a@example.com"),
        row(first: "John", last: "Smith", email1: "b@example.com")
      ]
      expect(matcher.pairs(rows)).to be_empty
    end

    it "normalises email case before matching" do
      rows = [
        row(first: "John", last: "Smith", email1: "John@Example.COM"),
        row(first: "John", last: "Smith", email1: "john@example.com")
      ]
      expect(matcher.pairs(rows)).to include([0, 1])
    end

    it "links via email2 cross-match (email2 matches another row's email1)" do
      rows = [
        row(first: "Jane", last: "Doe", email1: "jane@home.com", email2: "john@home.com"),
        row(first: "Jane", last: "Doe", email1: "john@home.com")
      ]
      expect(matcher.pairs(rows)).to include([0, 1])
    end

    it "skips rows with blank email" do
      rows = [
        row(first: "John", last: "Smith", email1: nil),
        row(first: "John", last: "Smith", email1: nil)
      ]
      expect(matcher.pairs(rows)).to be_empty
    end
  end

  describe "same_phone" do
    let(:matcher) { Matcher.new(:same_phone) }

    it "links two rows with the same phone1 (ignoring formatting) and same name" do
      rows = [
        row(first: "John", last: "Smith", phone1: "(555) 123-4567"),
        row(first: "John", last: "Smith", phone1: "555.123.4567")
      ]
      expect(matcher.pairs(rows)).to include([0, 1])
    end

    it "does not link rows with same phone but different names" do
      rows = [
        row(first: "John", last: "Smith", phone1: "5551234567"),
        row(first: "Jane", last: "Doe",   phone1: "5551234567")
      ]
      expect(matcher.pairs(rows)).to be_empty
    end

    it "links via phone2 cross-match" do
      rows = [
        row(first: "John", last: "Smith", phone1: "5559876543", phone2: "5551234567"),
        row(first: "John", last: "Smith", phone1: "5551234567")
      ]
      expect(matcher.pairs(rows)).to include([0, 1])
    end

    it "skips rows with blank phone" do
      rows = [
        row(first: "John", last: "Smith", phone1: nil),
        row(first: "John", last: "Smith", phone1: nil)
      ]
      expect(matcher.pairs(rows)).to be_empty
    end
  end

  describe "same_email_or_phone" do
    let(:matcher) { Matcher.new(:same_email_or_phone) }

    it "links rows that share email1" do
      rows = [
        row(first: "John", last: "Smith", email1: "j@example.com"),
        row(first: "John", last: "Smith", email1: "j@example.com")
      ]
      expect(matcher.pairs(rows)).to include([0, 1])
    end

    it "links rows that share phone1 when emails differ" do
      rows = [
        row(first: "John", last: "Smith", email1: "a@example.com", phone1: "5551234567"),
        row(first: "John", last: "Smith", email1: "b@example.com", phone1: "5551234567")
      ]
      expect(matcher.pairs(rows)).to include([0, 1])
    end

    it "handles transitive links: A-email-B, B-phone-C means A,B,C same group" do
      rows = [
        row(first: "John", last: "Smith", email1: "j@example.com", phone1: "1111111111"),
        row(first: "John", last: "Smith", email1: "j@example.com", phone1: "2222222222"),
        row(first: "John", last: "Smith", email1: "other@example.com", phone1: "2222222222")
      ]
      pairs = matcher.pairs(rows)
      # A-B via email, B-C via phone — union-find will merge all three
      expect(pairs).to include([0, 1])
      expect(pairs).to include([1, 2])
    end

    it "does not link rows with no name or contact overlap" do
      rows = [
        row(first: "John", last: "Smith", email1: "a@example.com", phone1: "1111111111"),
        row(first: "Jane", last: "Doe",   email1: "b@example.com", phone1: "2222222222")
      ]
      expect(matcher.pairs(rows)).to be_empty
    end
  end

  describe "input1-style columns (single Phone/Email)" do
    let(:matcher) { Matcher.new(:same_email) }

    it "works with single Email column" do
      rows = [
        { "FirstName" => "John", "LastName" => "Smith", "Email" => "j@example.com" },
        { "FirstName" => "John", "LastName" => "Smith", "Email" => "j@example.com" }
      ]
      expect(matcher.pairs(rows)).to include([0, 1])
    end
  end
end

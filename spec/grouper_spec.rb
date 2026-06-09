require "spec_helper"

RSpec.describe Grouper do
  describe "#group_ids" do
    it "assigns every element its own group when no unions are made" do
      grouper = Grouper.new(3)
      expect(grouper.group_ids).to eq([1, 2, 3])
    end

    it "merges two elements into the same group" do
      grouper = Grouper.new(3)
      grouper.union(0, 1)
      ids = grouper.group_ids
      expect(ids[0]).to eq(ids[1])
      expect(ids[2]).not_to eq(ids[0])
    end

    it "handles transitive merges correctly" do
      grouper = Grouper.new(4)
      grouper.union(0, 1)
      grouper.union(1, 2)
      ids = grouper.group_ids
      expect(ids[0]).to eq(ids[1])
      expect(ids[1]).to eq(ids[2])
      expect(ids[3]).not_to eq(ids[0])
    end

    it "assigns sequential IDs starting from 1" do
      grouper = Grouper.new(4)
      grouper.union(0, 2)
      grouper.union(1, 3)
      ids = grouper.group_ids
      expect(ids.min).to eq(1)
      expect(ids.uniq.sort).to eq([1, 2])
    end

    it "handles a single element" do
      grouper = Grouper.new(1)
      expect(grouper.group_ids).to eq([1])
    end

    it "handles merging all elements into one group" do
      grouper = Grouper.new(5)
      (0..3).each { |i| grouper.union(i, i + 1) }
      ids = grouper.group_ids
      expect(ids.uniq.size).to eq(1)
    end
  end
end

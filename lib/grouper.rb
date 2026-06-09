# Grouper uses a Union-Find (disjoint set) data structure to efficiently
# group rows that represent the same person transitively.
#
# For example, if row A matches row B via email, and row B matches row C via
# phone, all three are placed in the same group and assigned the same ID.
class Grouper
  def initialize(size)
    # Each element starts as its own parent (its own group)
    @parent = Array.new(size) { |i| i }
    @rank   = Array.new(size, 0)
  end

  # Find the root representative of the group containing +index+,
  # with path compression to flatten the tree over time.
  def find(index)
    if @parent[index] != index
      @parent[index] = find(@parent[index])
    end
    @parent[index]
  end

  # Merge the groups containing +a+ and +b+.
  # Uses union by rank to keep trees shallow.
  def union(a, b)
    root_a = find(a)
    root_b = find(b)
    return if root_a == root_b

    if @rank[root_a] < @rank[root_b]
      @parent[root_a] = root_b
    elsif @rank[root_a] > @rank[root_b]
      @parent[root_b] = root_a
    else
      @parent[root_b] = root_a
      @rank[root_a] += 1
    end
  end

  # Returns a Hash mapping each index to a sequential group ID (1-based).
  # Indices in the same group receive the same ID.
  def group_ids
    root_to_id = {}
    next_id = 1

    @parent.each_index.map do |i|
      root = find(i)
      unless root_to_id.key?(root)
        root_to_id[root] = next_id
        next_id += 1
      end
      root_to_id[root]
    end
  end
end

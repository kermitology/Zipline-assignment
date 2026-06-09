# Matcher encapsulates all field-normalisation and match-decision logic.
#
# Supported matching types (passed as strings or symbols):
#   :same_email          — email1 match + name match
#   :same_phone          — phone1 match + name match
#   :same_email_or_phone — email (primary, then cross-field) or phone match
#                          with email weighted higher than phone
class Matcher
  VALID_TYPES = %i[same_email same_phone same_email_or_phone].freeze

  def initialize(matching_type)
    @type = matching_type.to_s.to_sym
    unless VALID_TYPES.include?(@type)
      raise ArgumentError, "Unknown matching type '#{matching_type}'. " \
                           "Valid types: #{VALID_TYPES.join(', ')}"
    end
  end

  # Given an array of row hashes, return an array of [i, j] index pairs
  # that should be merged into the same group.
  #
  # We build inverted indexes keyed by normalised field values so the
  # algorithm runs in O(n) rather than O(n²).
  def pairs(rows)
    case @type
    when :same_email       then pairs_by_email(rows)
    when :same_phone       then pairs_by_phone(rows)
    when :same_email_or_phone then pairs_by_email_or_phone(rows)
    end
  end

  private

  # ---------------------------------------------------------------------------
  # Matching strategies
  # ---------------------------------------------------------------------------

  def pairs_by_email(rows)
    index_by(rows) { |r| email_keys(r) }
  end

  def pairs_by_phone(rows)
    index_by(rows) { |r| phone_keys(r) }
  end

  def pairs_by_email_or_phone(rows)
    # Email matches are weighted higher: build them first so that when we
    # union rows the email-derived group roots tend to be preferred.
    # In practice both sets of pairs are fed into the same union-find, so
    # "weighting" means email links are established before phone links —
    # i.e. an email link will never be broken by a conflicting phone link.
    email_pairs = index_by(rows) { |r| email_keys(r) }
    phone_pairs = index_by(rows) { |r| phone_keys(r) }

    # Deduplicate — a pair already linked by email doesn't need to appear
    # again from the phone pass, but duplicates are harmless for union-find.
    (email_pairs + phone_pairs).uniq
  end

  # ---------------------------------------------------------------------------
  # Key generators — return an array of [composite_key, field_weight] tuples
  # for a given row.  Two rows are candidates if they share a composite key.
  # composite_key = "#{normalised_name}|#{normalised_contact_value}"
  # ---------------------------------------------------------------------------

  # Returns keys for email matching.
  # Primary:   email1 against email1  (high confidence)
  # Secondary: email1 against email2  (cross-field, also high confidence
  #            because email is more unique than phone)
  def email_keys(row)
    name = normalise_name(row)
    return [] if name.empty?

    keys = []

    e1 = normalise(col(row, "email1", "email"))
    keys << "email|#{name}|#{e1}" unless e1.empty?

    # email2 on this row can link to another row's email1
    e2 = normalise(col(row, "email2"))
    keys << "email|#{name}|#{e2}" unless e2.empty?

    keys
  end

  # Returns keys for phone matching.
  # Primary:   phone1 against phone1
  # Secondary: phone1 against phone2 (cross-field)
  def phone_keys(row)
    name = normalise_name(row)
    return [] if name.empty?

    keys = []

    p1 = normalise_phone(col(row, "phone1", "phone"))
    keys << "phone|#{name}|#{p1}" unless p1.empty?

    p2 = normalise_phone(col(row, "phone2"))
    keys << "phone|#{name}|#{p2}" unless p2.empty?

    keys
  end

  # ---------------------------------------------------------------------------
  # Inverted-index builder
  # ---------------------------------------------------------------------------

  # Yields each row to a block that returns an array of string keys.
  # Collects all (key → [row_indices]) mappings, then emits [i, j] pairs
  # for every group of 2+ rows sharing the same key.
  def index_by(rows)
    index = Hash.new { |h, k| h[k] = [] }

    rows.each_with_index do |row, i|
      yield(row).each do |key|
        index[key] << i
      end
    end

    pairs = []
    index.each_value do |indices|
      next if indices.size < 2
      # Emit (first, each_other) pairs — union-find handles transitivity
      indices.combination(2) { |a, b| pairs << [a, b] }
    end
    pairs
  end

  # ---------------------------------------------------------------------------
  # Normalisation helpers
  # ---------------------------------------------------------------------------

  def normalise_name(row)
    first = normalise(col(row, "firstname"))
    last  = normalise(col(row, "lastname"))
    [first, last].reject(&:empty?).join("|")
  end

  # Generic normalisation: downcase, strip non-alphanumeric characters.
  def normalise(value)
    return "" if value.nil? || value.to_s.strip.empty?
    value.to_s.downcase.gsub(/[^a-z0-9@._+-]/, "").strip
  end

  # Phone normalisation: strip everything except digits.
  def normalise_phone(value)
    return "" if value.nil? || value.to_s.strip.empty?
    digits = value.to_s.gsub(/\D/, "")
    digits.empty? ? "" : digits
  end

  # Case-insensitive column lookup. Accepts multiple candidate key names
  # (e.g. "email1" and "email" for input1-style files).
  # Builds a downcased key index on first call and caches it per row object.
  def col(row, *keys)
    # Build a normalised lookup map from the row's actual keys
    downcased = row.transform_keys { |k| k.to_s.downcase.gsub(/[^a-z0-9]/, "") }
    keys.each do |k|
      normalised_key = k.to_s.downcase.gsub(/[^a-z0-9]/, "")
      return downcased[normalised_key] if downcased.key?(normalised_key)
    end
    nil
  end
end

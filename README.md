# Grouping Exercise

Identifies rows in a CSV file that represent the same person and prepends a
sequential group ID to each row in the output.

## Requirements

- Ruby 2.7+
- RSpec (for tests): `gem install rspec` or `apt-get install ruby-rspec`

## Usage

```bash
bin/group <file> <matching_type>
```

Output is written to stdout. Redirect to save to a file:

```bash
bin/group input1.csv same_email > output.csv
```

### Matching Types

| Type | Description |
|------|-------------|
| `same_email` | Rows with the same `email1` (or `Email`) and the same name |
| `same_phone` | Rows with the same `phone1` (or `Phone`) and the same name |
| `same_email_or_phone` | Either email or phone match, with email weighted higher. Matches are transitive — if A matches B by email and B matches C by phone, all three are the same person. |

### Examples

```bash
bin/group data/input1.csv same_email
bin/group data/input2.csv same_phone
bin/group data/input3.csv same_email_or_phone
```

## CSV Format

The program handles two input formats automatically:

- **Single contact columns**: `FirstName`, `LastName`, `Phone`, `Email`, `Zip`
- **Dual contact columns**: `FirstName`, `LastName`, `Phone1`, `Phone2`, `Email1`, `Email2`, `Zip`

Column names are matched case-insensitively. Extra columns are passed through
unchanged.

## Matching Logic

Two rows are considered the same person when **both** conditions hold:

1. **Name matches** — `FirstName` + `LastName` after normalisation
   (lowercased, punctuation stripped). Simple exact match to start; fuzzy
   matching (e.g. Jaro-Winkler) can be added later.
2. **Contact matches** — determined by the chosen matching type:
   - `email1` is the primary email; `email2` may cross-match against another
     row's `email1` (indicating the same person under a different primary
     address).
   - `phone1` is the primary phone; `phone2` may cross-match similarly.
   - Phone numbers are normalised to digits only before comparison.
   - Email is weighted higher than phone: when using `same_email_or_phone`,
     email links are established first so they are never overridden by a
     conflicting phone link.

Grouping is **transitive** via a Union-Find (disjoint set) data structure —
chains of linked records all receive the same group ID.

## Project Structure

```
assignment/
├── bin/
│   └── group              # CLI entry point
├── lib/
│   ├── csv_processor.rb   # Orchestrates read → match → group → write
│   ├── grouper.rb         # Union-Find for transitive grouping
│   └── matcher.rb         # Matching type logic and field normalisation
├── spec/
│   ├── spec_helper.rb
│   ├── csv_processor_spec.rb
│   ├── grouper_spec.rb
│   └── matcher_spec.rb
├── Gemfile
└── README.md
```

## Running Tests

```bash
rspec --format documentation
```

## AI Usage

This solution was developed with Claude as a collaborative pair-programming
partner. The overall architecture (union-find grouper, inverted-index matcher,
CSV processor pipeline, CLI entry point) was designed through a structured
requirements conversation before any code was written. Claude generated the
initial implementations of all four files and the full test suite.

Key course corrections made during the session:

- **Column name case sensitivity**: Claude's initial matcher used hard-coded
  lowercase key names (`row["email1"]`) which failed against real CSV data
  with mixed-case headers (`"Email1"`, `"FirstName"`). This was caught
  immediately by the test suite and fixed by adding a `col()` helper that
  normalises all keys to lowercase before lookup.
- **Input1 single-column fallback**: The simpler `input1.csv` uses `Email`
  and `Phone` instead of `Email1`/`Phone1`. The `col()` helper was extended
  to accept multiple candidate key names so both formats work without
  branching logic in the matching methods.

Prompts used: The full conversation is available in the project's submission
context. At a high level, the prompts covered: reading and clarifying the
README requirements, deciding on matching semantics (primary vs secondary
fields, name weighting, fuzzy vs exact), agreeing on project structure, then
iterating through the implementation with tests driving each fix.

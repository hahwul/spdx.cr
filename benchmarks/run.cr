require "../src/spdx"
require "digest/crc32"

# Measure the operation only. Keep the result live and verify it outside the loop.
private def measure(&)
  # A fixed amount of work lets external tools compare CPU time and peak RSS.
  if ARGV.includes?("--fixed")
    before = GC.stats.total_bytes
    start = Time.instant
    value = yield
    99.times { value = yield }
    elapsed = (Time.instant - start).total_nanoseconds
    allocated = GC.stats.total_bytes - before
    return {Digest::CRC32.checksum(value.to_s), elapsed / 100, allocated / 100}
  end

  value = yield
  count = 1
  loop do
    start = Time.instant
    count.times { value = yield }
    break if Time.instant - start >= 1.millisecond || count >= 65536
    count *= 2
  end

  times = [] of Float64
  allocations = [] of Float64
  5.times do
    before = GC.stats.total_bytes
    start = Time.instant
    count.times { value = yield }
    times << (Time.instant - start).total_nanoseconds / count
    allocations << (GC.stats.total_bytes - before) / count
  end
  {Digest::CRC32.checksum(value.to_s), times.sort![2], allocations.sort![2]}
end

private def run_case(op, fixture, size)
  if op.in?({"classification", "syntax", "bounded", "render-id", "diagnostics"})
    return run_batch_case(op, fixture, size)
  end

  if op.in?({"licenses", "exceptions", "current", "approved", "combined"})
    return run_extended_case(op, fixture, size)
  end

  atom = case fixture
         when "simple"    then "MIT"
         when "compound"  then "(Apache-2.0 OR BSD-3-Clause)"
         when "plus"      then "GPL-2.0+"
         when "exception" then "GPL-2.0-only WITH Classpath-exception-2.0"
         when "reference" then "DocumentRef-package:LicenseRef-local"
         else                  raise "Unknown fixture"
         end
  expr = Array.new(size, atom).join(" AND ")
  case op
  when "tokens"    then measure { Spdx::Expression::Tokenizer.new(expr).tokenize.size }
  when "parse"     then measure { Spdx.parse(expr).class.name }
  when "normalize" then measure { Spdx::Expression::Formatter.normalize(expr) }
  when "validate"  then measure { Spdx.validate_expression(expr).warnings }
  when "valid"     then measure { Spdx.valid_expression?(expr) }
  else                  raise "Unknown operation"
  end
end

private def run_extended_case(op, fixture, size)
  terms = case fixture
          when "acronyms"    then %w[GPL MIT bsd apache]
          when "full"        then ["Public License", "Lesser General", "Font License", "Apache License"]
          when "punctuation" then %w[-2.0 -only 1.1 +]
          when "broad"       then %w[e a i o]
          when "none"        then %w[Missing999 Unknown000 NotThere NoSuchEntry]
          else                    raise "Unknown query"
          end
  queries = Array.new(size) { |i| terms[i % terms.size] }
  list = Spdx::LicenseList
  case op
  when "licenses"   then measure { queries.map { |q| list.search(q).map(&.id) } }
  when "exceptions" then measure { queries.map { |q| list.search_exceptions(q).map(&.id) } }
  when "current"    then measure { queries.map { |q| list.search(q).reject(&.deprecated?).map(&.id) } }
  when "approved"   then measure { queries.map { |q| list.search(q).select(&.osi_approved?).map(&.id) } }
  when "combined"   then measure { queries.map { |q| list.search(q).size + list.search_exceptions(q).size } }
  else                   raise "Unknown operation"
  end
end

private def run_batch_case(op, fixture, size)
  pool = case fixture
         when "short-ids" then %w[MIT ISC Zlib]
         when "versioned" then %w[Apache-2.0 GPL-2.0-only BSD-3-Clause MPL-2.0]
         when "later"     then %w[GPL-2.0+ LGPL-2.1+ GPL-3.0+]
         when "reserved"  then %w[NONE NOASSERTION]
         when "local-id"  then %w[Internal-A Example.1 Unlisted-2.0]
         else                  raise "Unknown example"
         end
  values = Array.new(size) { |i| pool[i % pool.size] }
  case op
  when "classification" then measure { values.map { |s| Spdx.parse(s).class.name } }
  when "syntax"         then measure { values.map { |s| Spdx.valid_expression?(s) } }
  when "bounded"        then measure { values.map { |s| Spdx.parse(s, max_bytes: 64).to_s } }
  when "render-id"      then measure { values.map { |s| Spdx::Expression::Formatter.normalize(s) } }
  when "diagnostics"    then measure { values.map { |s| result = Spdx.validate_expression(s); {result.errors, result.warnings} } }
  else                       raise "Unknown operation"
  end
end

# Read a subset or the entire case file on standard input.
STDIN.each_line do |line|
  next if line.empty? || line.starts_with?('#')
  fields = line.split('\t')
  crc, elapsed, allocated = run_case(fields[0], fields[1], fields[2].to_i)
  if expected = fields[3]?
    raise "Result changed for #{line} (got #{crc})" unless expected.to_u32 == crc
  end
  puts "#{fields[0]}\t#{fields[1]}\t#{fields[2]}\t#{crc}\t#{elapsed.round(2)}\t#{allocated.round(2)}"
  STDOUT.flush
end

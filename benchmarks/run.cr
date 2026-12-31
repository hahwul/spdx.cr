require "../src/spdx"
require "digest/crc32"

# Measure the operation only. Keep the result live and verify it outside the loop.
private def measure(&)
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

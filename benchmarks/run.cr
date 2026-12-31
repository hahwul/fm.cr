require "../src/fm"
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
  line = case fixture
         when "ascii"       then "user: Please summarize."
         when "utf8"        then "user: 대화를 요약해 주세요."
         when "padding"     then "   response: Ready.  "
         when "long"        then "tool: " + "item " * 100
         when "blank-lines" then "response: line\n\n"
         else                    raise "Unknown fixture"
         end
  text = Array.new(size, line).join('\n')
  budget = case op
           when "tiny"      then 4
           when "short"     then 16
           when "paragraph" then 64
           when "summary"   then 200
           when "context"   then 800
           else                  raise "Unknown operation"
           end
  measure do
    chunks = [] of String
    Fm.each_transcript_chunk(text, budget, 4) { |part| chunks << part }
    chunks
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

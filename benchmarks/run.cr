require "../src/fm"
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
  if op.in?({"budget-8", "budget-32", "budget-96", "budget-256", "budget-1024"})
    return run_batch_case(op, fixture, size)
  end

  if op.in?({"schema", "arguments", "normalized", "emit", "wire"})
    return run_extended_case(op, fixture, size)
  end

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

private def run_extended_case(op, fixture, size)
  field = case fixture
          when "strings"    then %({"type":"string","description":"Value"})
          when "constant"   then %({"type":"integer","const":3})
          when "collection" then %({"type":"array","items":{"type":"string"}})
          when "union"      then %({"oneOf":[{"type":"string"},{"type":"boolean"}]})
          when "object"     then %({"properties":{"part_name":{"type":"string"}}})
          else                   raise "Unknown schema"
          end
  fields = Array.new(size) { |i| %("field_#{i}":#{field}) }.join(",")
  source = %({"properties":{#{fields}}})
  doc = JSON.parse(source)
  ready = Fm::Schema.normalize(doc)
  case op
  when "schema"     then measure { Fm::Schema.normalize(doc)["properties"].as_h.size }
  when "arguments"  then measure { Fm::Schema.normalize_arguments(doc, "Example")["x-order"].as_a.size }
  when "normalized" then measure { Fm::Schema.normalize(ready)["title"].as_s }
  when "emit"       then measure { Fm::Schema.normalize(doc).to_json }
  when "wire"       then measure { Fm::Schema.normalize_json(source) }
  else                   raise "Unknown operation"
  end
end

private def run_batch_case(op, fixture, size)
  lines = Array.new(size) do |i|
    case fixture
    when "windows"       then "user: transcript #{i}\r\n"
    when "multilingual"  then "도구 응답 #{i}: 완료\r\n"
    when "indented"      then "   assistant: example #{i}   \r\n"
    when "mixed-endings" then i.even? ? "start #{i}\r\n" : "end #{i}\n"
    when "oversize"      then "summary " + ("word " * 80) + "\r\n"
    else                      raise "Unknown input"
    end
  end
  text = lines.join
  budget = op.lchop("budget-").to_i
  measure do
    chunks = [] of String
    Fm.each_transcript_chunk(text, budget, 4) { |chunk| chunks << chunk }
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

require "./spec_helper"

describe Fm do
  it "preserves line reader and chunk trimming semantics for mixed endings" do
    ["  a\r\nb\r\n", "  a\rb\r\n\r\n한글\n  c\r", "abc\r\n\n   \r\n", "\r\n x\r\r\n y ", "x\ry\nabc\r\n\n"].each do |text|
      (1..16).each do |budget|
        expected = [] of String
        current = [] of String
        used = 0
        text.each_line do |line|
          if used > 0 && used + line.bytesize + 1 > budget
            expected << current.join('\n').rstrip
            current.clear
            used = 0
          end
          current << line
          used += line.bytesize + 1
        end
        final = current.join('\n').strip
        expected << final unless final.empty?
        actual = [] of String
        Fm.each_transcript_chunk(text, budget, 1) { |s| actual << s }
        actual.should eq(expected)
      end
    end
  end
end

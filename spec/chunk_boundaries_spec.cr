require "./spec_helper"

describe "Transcript chunk boundaries" do
  it "preserves leading spaces on intermediate chunks and trims the final one" do
    chunks = [] of String
    Fm.each_transcript_chunk("  a\n한글\n\n b  ", 4, 1) { |chunk| chunks << chunk }
    chunks.should eq(["  a", "한글", "", "b"])
  end

  it "groups complete lines with or without a final LF" do
    ["a\nb\nc", "a\nb\nc\n", "a\r\nb\r\nc"].each do |text|
      chunks = [] of String
      Fm.each_transcript_chunk(text, 4, 1) { |chunk| chunks << chunk }
      chunks.should eq(["a\nb", "c"])
    end
  end
end

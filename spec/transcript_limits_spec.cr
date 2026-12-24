require "spec"
require "../src/fm/transcript"
require "../src/fm/response"

describe Fm::Transcript do
  it "checks the original byte count before restoration" do
    raw = %({"value":"한"} )
    Fm::Transcript.from_json(raw, max_bytes: raw.bytesize).to_json.should eq(raw)
    expect_raises(ArgumentError, "exceeds") { Fm::Transcript.from_json(raw, max_bytes: raw.size) }
    expect_raises(ArgumentError, "non-negative") { Fm::Transcript.from_json("", max_bytes: -1) }
  end
end

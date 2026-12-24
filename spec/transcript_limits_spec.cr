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

describe Fm::Usage do
  it "omits provider metadata from nested inspection but retains it in JSON" do
    usage = Fm::Usage.new(2, 0, 3, 0, metadata: JSON::Any.new("private-field"))
    usage.inspect.should contain("total_tokens: 5")
    [usage].inspect.should_not contain("private-field")
    usage.to_json.should contain("private-field")
  end
end

describe "Malformed transcript encoding" do
  it "preserves the original bytes but embeds invalid UTF-8 as null" do
    raw = %({"transcript":{"entries":[{"text":"\xFF"}]}})
    transcript = Fm::Transcript.from_json(raw)
    transcript.to_any.raw.should be_nil
    transcript.entries.should be_empty
    transcript.to_json.should eq(raw)
    {"saved" => transcript}.to_json.should eq(%({"saved":null}))
  end
end

require "./spec_helper"

private struct TestPerson
  include JSON::Serializable
  include Fm::Generable

  getter name : String
  getter age : Int32
  getter active : Bool
end

private struct TestWithOptional
  include JSON::Serializable
  include Fm::Generable

  getter name : String
  getter nickname : String?
  getter score : Float64
  getter tags : Array(String)
end

private struct TestNested
  include JSON::Serializable
  include Fm::Generable

  getter person : TestPerson
  getter label : String
end

# Not `private`: `Generable` names a field's type (`Array(TestTreeNode)`) from
# inside `Fm::Generable`, where a file-private type is not visible.
class TestTreeNode
  include JSON::Serializable
  include Fm::Generable

  getter name : String
  getter children : Array(TestTreeNode)
  getter parent : TestTreeNode?
end

struct TestForest
  include JSON::Serializable
  include Fm::Generable

  getter trees : Array(TestTreeNode)
end

struct TestMoney
  include JSON::Serializable
  include Fm::Generable

  getter cents : Int32

  def self.json_schema : JSON::Any
    JSON.parse(%({"type":"object","properties":{"cents":{"type":"integer","minimum":0}},"required":["cents"]}))
  end
end

struct TestOrder
  include JSON::Serializable
  include Fm::Generable

  getter total : TestMoney
end

struct TestWrap(T)
  include JSON::Serializable
  include Fm::Generable

  getter value : T
end

struct TestWrapPair
  include JSON::Serializable
  include Fm::Generable

  getter number : TestWrap(Int32)
  getter word : TestWrap(String)
end

private struct TestWithJsonField
  include JSON::Serializable
  include Fm::Generable

  @[JSON::Field(key: "full_name")]
  getter name : String

  @[JSON::Field(ignore: true)]
  getter internal_id : Int32 = 0
end

private struct TestWithGuide
  include JSON::Serializable
  include Fm::Generable

  @[Fm::Guide(any_of: ["G", "PG", "PG-13", "R", "NC-17"])]
  getter rating : String

  @[Fm::Guide(minimum: 0, maximum: 10)]
  getter score : Int32

  @[Fm::Guide(pattern: "^[A-Z]")]
  getter title : String

  @[Fm::Guide(min_items: 1, max_items: 5)]
  getter genres : Array(String)

  @[Fm::Guide(count: 3)]
  getter top_three : Array(String)

  @[Fm::Guide(constant: "movie")]
  getter kind : String

  @[Fm::Guide(description: "Release year of the movie")]
  getter year : Int32
end

private struct TestWithStackedGuides
  include JSON::Serializable
  include Fm::Generable

  @[Fm::Guide(description: "Log level setting")]
  @[Fm::Guide(any_of: ["debug", "info", "warn", "error"])]
  getter log_level : String

  @[Fm::Guide(minimum: 1)]
  @[Fm::Guide(maximum: 10)]
  @[Fm::Guide(description: "Priority")]
  getter priority : Int32

  @[Fm::Guide(minimum: 1)]
  @[Fm::Guide(minimum: 5)]
  getter last_wins : Int32
end

private struct TestWithNumericConstant
  include JSON::Serializable
  include Fm::Generable

  @[Fm::Guide(constant: 42)]
  getter answer : Int32
end

private struct TestWithFloatGuide
  include JSON::Serializable
  include Fm::Generable

  @[Fm::Guide(minimum: 0.5, maximum: 9.5)]
  getter score : Float64

  @[Fm::Guide(minimum: 0, maximum: 0)]
  getter zero : Int32

  @[Fm::Guide(min_items: 0, max_items: 0)]
  getter nothing : Array(String)
end

private enum TestColor
  Red
  Green
  Blue
end

@[Flags]
private enum TestPermission
  Read
  Write
  Execute
end

private struct TestWithFlagsEnum
  include JSON::Serializable
  include Fm::Generable

  getter permissions : TestPermission
end

private struct TestWithHash
  include JSON::Serializable
  include Fm::Generable

  getter metadata : Hash(String, String)
end

private struct TestWithEnum
  include JSON::Serializable
  include Fm::Generable

  getter color : TestColor
end

private struct TestWithUnion
  include JSON::Serializable
  include Fm::Generable

  getter value : String | Int32
end

private struct TestWithNilableUnion
  include JSON::Serializable
  include Fm::Generable

  getter value : (String | Int32)?
end

private struct TestWithAllInts
  include JSON::Serializable
  include Fm::Generable

  getter i8 : Int8
  getter i16 : Int16
  getter i64 : Int64
  getter u8 : UInt8
  getter u16 : UInt16
  getter u32 : UInt32
  getter u64 : UInt64
end

private struct TestWithFloat32
  include JSON::Serializable
  include Fm::Generable

  getter score : Float32
end

private struct TestWithDefault
  include JSON::Serializable
  include Fm::Generable

  getter name : String
  getter label : String = "default"
end

private struct TestWithUnsupportedType
  include JSON::Serializable
  include Fm::Generable

  getter name : String
  getter created_at : Time
end

private struct TestSavedSession
  include JSON::Serializable

  getter label : String
  getter transcript : Fm::Transcript
end

private class TestTool < Fm::Tool
  def name : String
    "testTool"
  end

  def description : String
    "A test tool"
  end

  def arguments_schema : JSON::Any
    JSON.parse(%({"type":"object","properties":{"input":{"type":"string"}},"required":["input"]}))
  end

  def call(arguments : JSON::Any) : Fm::ToolOutput
    Fm::ToolOutput.new("result: #{arguments["input"]}")
  end
end

describe Fm do
  it "has a version" do
    Fm::VERSION.should_not be_nil
    Fm::VERSION.should eq "0.3.0"
  end

  describe Fm::GenerationOptions do
    it "creates default options" do
      opts = Fm::GenerationOptions.default
      opts.temperature.should be_nil
      opts.sampling.should be_nil
      opts.max_response_tokens.should be_nil
      opts.tool_calling_mode.should be_nil
    end

    it "creates options with parameters" do
      opts = Fm::GenerationOptions.new(temperature: 0.7, max_response_tokens: 500_u32)
      opts.temperature.should eq 0.7
      opts.max_response_tokens.should eq 500_u32
    end

    it "serializes to JSON" do
      opts = Fm::GenerationOptions.new(temperature: 0.7, max_response_tokens: 100_u32)
      json = opts.to_json
      json.should contain("temperature")
      json.should contain("0.7")
      json.should contain("maximumResponseTokens")
      json.should contain("100")
    end

    it "serializes empty options" do
      opts = Fm::GenerationOptions.default
      json = opts.to_json
      json.should eq("{}")
    end

    it "serializes sampling strategy" do
      opts = Fm::GenerationOptions.new(sampling: Fm::Sampling::Greedy)
      json = opts.to_json
      json.should contain("greedy")
    end

    it "serializes random sampling strategy" do
      opts = Fm::GenerationOptions.new(sampling: Fm::Sampling::Random)
      json = opts.to_json
      json.should contain("random")
    end

    it "serializes the macOS 27 tool calling policy" do
      options = Fm::GenerationOptions.new(tool_calling_mode: Fm::ToolCallingMode::Required)

      options.tool_calling_mode.should eq Fm::ToolCallingMode::Required
      options.to_json.should eq %({"toolCallingMode":"required"})
    end
  end

  describe Fm::ContextOptions do
    it "serializes schema and standard reasoning options" do
      options = Fm::ContextOptions.new(
        include_schema_in_prompt: false,
        reasoning_level: Fm::ReasoningLevel.deep,
      )

      options.empty?.should be_false
      options.to_json.should eq %({"includeSchemaInPrompt":false,"reasoningLevel":"deep"})
    end

    it "supports provider-specific reasoning levels" do
      level = Fm::ReasoningLevel.custom("extended")
      options = Fm::ContextOptions.new(reasoning_level: level)

      level.value.should eq "extended"
      options.to_json.should eq %({"reasoningLevel":"extended"})
    end

    it "rejects an empty custom reasoning level" do
      expect_raises(ArgumentError, "reasoning level must not be empty") do
        Fm::ReasoningLevel.custom("")
      end
    end

    # Generation and context options travel as one JSON payload. Callers that
    # pass no context options must keep producing the pre-macOS 27 payload
    # byte-for-byte, otherwise the native side stops taking the legacy path.
    it "leaves the request payload untouched without context options" do
      options = Fm::GenerationOptions.new(temperature: 0.5)

      Fm::Session.request_options_json(options, Fm::ContextOptions.default)
        .should eq options.to_json
    end

    it "nests context options inside the request payload" do
      options = Fm::GenerationOptions.new(max_response_tokens: 128_u32)
      context = Fm::ContextOptions.new(reasoning_level: Fm::ReasoningLevel.light)

      json = JSON.parse(Fm::Session.request_options_json(options, context))
      json["maximumResponseTokens"].as_i.should eq 128
      json["contextOptions"]["reasoningLevel"].as_s.should eq "light"
    end

    it "preserves full-width seeds and escaped context strings in one payload" do
      options = Fm::GenerationOptions.new(seed: UInt64::MAX)
      context = Fm::ContextOptions.new(reasoning_level: Fm::ReasoningLevel.custom("a\"b"))
      payload = Fm::Session.request_options_json(options, context)
      payload.should eq %(#{options.to_json.rchop('}')},"contextOptions":#{context.to_json}})
    end

    it "nests context options onto an otherwise empty payload" do
      context = Fm::ContextOptions.new(include_schema_in_prompt: false)

      Fm::Session.request_options_json(Fm::GenerationOptions.default, context)
        .should eq %({"contextOptions":{"includeSchemaInPrompt":false}})
    end
  end

  describe Fm::SamplingMode do
    it "creates greedy mode" do
      mode = Fm::SamplingMode.greedy
      mode.strategy.should eq Fm::Sampling::Greedy
      mode.top.should be_nil
      mode.probability_threshold.should be_nil
      mode.seed.should be_nil
    end

    it "creates random mode with defaults" do
      mode = Fm::SamplingMode.random
      mode.strategy.should eq Fm::Sampling::Random
      mode.top.should be_nil
      mode.probability_threshold.should be_nil
      mode.seed.should be_nil
    end

    it "creates random mode with top-k" do
      mode = Fm::SamplingMode.random(top: 40)
      mode.top.should eq 40
      mode.probability_threshold.should be_nil
    end

    it "creates random mode with top-p (probability_threshold)" do
      mode = Fm::SamplingMode.random(probability_threshold: 0.9)
      mode.probability_threshold.should eq 0.9
      mode.top.should be_nil
    end

    it "creates random mode with seed" do
      mode = Fm::SamplingMode.random(seed: 42_u64)
      mode.seed.should eq 42_u64
    end

    it "raises when both top and probability_threshold are specified" do
      expect_raises(ArgumentError, "Cannot specify both top") do
        Fm::SamplingMode.random(top: 40, probability_threshold: 0.9)
      end
    end

    it "creates from Sampling enum" do
      mode = Fm::SamplingMode.from_sampling(Fm::Sampling::Greedy)
      mode.strategy.should eq Fm::Sampling::Greedy
    end
  end

  describe "GenerationOptions with SamplingMode" do
    it "serializes sampling_mode with top-k" do
      mode = Fm::SamplingMode.random(top: 50)
      opts = Fm::GenerationOptions.new(sampling_mode: mode)
      json = opts.to_json
      json.should contain(%("mode":"random"))
      json.should contain(%("top":50))
    end

    it "serializes sampling_mode with top-p" do
      mode = Fm::SamplingMode.random(probability_threshold: 0.85)
      opts = Fm::GenerationOptions.new(sampling_mode: mode)
      json = opts.to_json
      json.should contain(%("mode":"random"))
      json.should contain(%("probabilityThreshold":0.85))
    end

    it "serializes greedy sampling_mode" do
      mode = Fm::SamplingMode.greedy
      opts = Fm::GenerationOptions.new(sampling_mode: mode)
      json = opts.to_json
      json.should contain(%("mode":"greedy"))
    end

    it "serializes sampling_mode with seed" do
      mode = Fm::SamplingMode.random(seed: 123_u64)
      opts = Fm::GenerationOptions.new(sampling_mode: mode)
      json = opts.to_json
      json.should contain(%("seed":123))
    end

    it "prefers sampling_mode over sampling" do
      mode = Fm::SamplingMode.random(top: 10)
      opts = Fm::GenerationOptions.new(sampling: Fm::Sampling::Greedy, sampling_mode: mode)
      opts.effective_sampling_mode.not_nil!.strategy.should eq Fm::Sampling::Random
      opts.effective_sampling_mode.not_nil!.top.should eq 10
    end

    it "falls back to sampling when sampling_mode is nil" do
      opts = Fm::GenerationOptions.new(sampling: Fm::Sampling::Greedy)
      opts.effective_sampling_mode.not_nil!.strategy.should eq Fm::Sampling::Greedy
    end

    it "does not duplicate seed when sampling_mode already carries one" do
      mode = Fm::SamplingMode.random(seed: 42_u64)
      opts = Fm::GenerationOptions.new(sampling_mode: mode, seed: 99_u64)
      json = opts.to_json
      # seed should appear only once (inside the sampling object)
      json.scan(/"seed"/).size.should eq 1
      json.should contain(%("seed":42))
      json.should_not contain(%("seed":99))
    end

    it "emits top-level seed when sampling_mode has no seed" do
      mode = Fm::SamplingMode.random(top: 10)
      opts = Fm::GenerationOptions.new(sampling_mode: mode, seed: 77_u64)
      json = opts.to_json
      json.should contain(%("seed":77))
    end
  end

  describe Fm::Response do
    it "holds content" do
      response = Fm::Response.new("Hello, world!")
      response.content.should eq "Hello, world!"
      response.to_s.should eq "Hello, world!"
    end

    it "writes to IO" do
      response = Fm::Response.new("test output")
      io = IO::Memory.new
      response.to_s(io)
      io.to_s.should eq "test output"
    end

    it "carries macOS 27 response token usage" do
      usage = Fm::Usage.from_json(
        %({"inputTokens":12,"cachedInputTokens":3,"outputTokens":8,"reasoningTokens":2,"totalTokens":20,"metadata":{"provider":"system"}})
      )
      response = Fm::Response.new("done", usage)

      response.usage.should eq usage
      usage.input_tokens.should eq 12
      usage.cached_input_tokens.should eq 3
      usage.output_tokens.should eq 8
      usage.reasoning_tokens.should eq 2
      usage.total_tokens.should eq 20
      usage.metadata.not_nil!["provider"].as_s.should eq "system"
    end
  end

  describe Fm::Usage do
    it "derives the total from the input and output counts" do
      usage = Fm::Usage.new(
        input_tokens: 12_i64,
        cached_input_tokens: 3_i64,
        output_tokens: 8_i64,
        reasoning_tokens: 2_i64,
      )

      usage.total_tokens.should eq 20
      usage.metadata.should be_nil
    end

    it "keeps an explicit total" do
      usage = Fm::Usage.new(
        input_tokens: 12_i64,
        cached_input_tokens: 3_i64,
        output_tokens: 8_i64,
        reasoning_tokens: 2_i64,
        total_tokens: 25_i64,
      )

      usage.total_tokens.should eq 25
    end
  end

  describe Fm::ToolOutput do
    it "holds string content" do
      output = Fm::ToolOutput.new("result text")
      output.content.should eq "result text"
    end

    it "holds JSON content" do
      json = JSON.parse(%({"key":"value"}))
      output = Fm::ToolOutput.new(json: json)
      output.content.should eq %({"key":"value"})
    end
  end

  describe Fm::ToolResult do
    it "creates success result" do
      output = Fm::ToolOutput.new("OK")
      result = Fm::ToolResult.success(output)
      result.success.should be_true
      result.content.should eq "OK"
      json = result.to_json
      json.should contain(%("success":true))
      json.should contain(%("content":"OK"))
    end

    it "creates error result" do
      result = Fm::ToolResult.error("something went wrong")
      result.success.should be_false
      result.error.should eq "something went wrong"
      json = result.to_json
      json.should contain(%("success":false))
      json.should contain(%("error":"something went wrong"))
    end
  end

  describe Fm::Tool do
    it "serializes tool definitions to JSON" do
      tools = [TestTool.new] of Fm::Tool
      json = Fm::Tool.tools_to_json(tools)
      parsed = JSON.parse(json)
      parsed.as_a.size.should eq 1
      tool_def = parsed[0]
      tool_def["name"].as_s.should eq "testTool"
      tool_def["description"].as_s.should eq "A test tool"
      schema = tool_def["argumentsSchema"]
      schema["type"].as_s.should eq "object"
      schema["properties"]["input"]["type"].as_s.should eq "string"
    end

    it "invokes tool and returns output" do
      tool = TestTool.new
      args = JSON.parse(%({"input":"hello"}))
      output = tool.call(args)
      output.content.should eq %(result: hello)
    end
  end

  describe "error classes" do
    it "creates ModelNotAvailableError" do
      err = Fm::ModelNotAvailableError.new("custom message")
      err.message.should eq "custom message"
    end

    it "creates DeviceNotEligibleError with default message" do
      err = Fm::DeviceNotEligibleError.new
      err.message.should eq "Device is not eligible for Apple Intelligence"
    end

    it "creates AppleIntelligenceNotEnabledError with default message" do
      err = Fm::AppleIntelligenceNotEnabledError.new
      err.message.should eq "Apple Intelligence is not enabled in system settings"
    end

    it "creates ModelNotReadyError with default message" do
      err = Fm::ModelNotReadyError.new
      err.message.should eq "Model is not ready (downloading or other system reasons)"
    end

    it "creates GenerationError" do
      err = Fm::GenerationError.new("generation failed")
      err.message.should eq "generation failed"
    end

    it "preserves Exception's cause initializer contract" do
      cause = IO::Error.new("root cause")
      err = Fm::GenerationError.new("generation failed", cause: cause)
      err.cause.should be cause
    end

    it "creates TimeoutError" do
      err = Fm::TimeoutError.new("timed out")
      err.message.should eq "timed out"
    end

    it "creates InvalidInputError" do
      err = Fm::InvalidInputError.new("bad input")
      err.message.should eq "bad input"
    end

    it "creates ToolCallError with tool context" do
      err = Fm::ToolCallError.new("myTool", "something broke", %({"arg":"val"}))
      err.tool_name.should eq "myTool"
      err.arguments_json.should eq %({"arg":"val"})
      err.message.should eq "Tool 'myTool' failed: something broke"
    end

    it "creates InternalError" do
      err = Fm::InternalError.new("internal issue")
      err.message.should eq "internal issue"
    end
  end

  describe "context utilities" do
    it "estimates tokens" do
      Fm.estimate_tokens("abcd", 4).should eq 1
      Fm.estimate_tokens("abcde", 4).should eq 2
      Fm.estimate_tokens("", 4).should eq 0
    end

    it "creates default ContextLimit" do
      limit = Fm::ContextLimit.default_on_device
      limit.max_tokens.should eq 4096
      limit.reserved_response_tokens.should eq 512
      limit.chars_per_token.should eq 4
    end

    it "computes compacted_instructions" do
      Fm.compacted_instructions(nil, "").should be_nil
      Fm.compacted_instructions("You are helpful.", "").should eq "You are helpful."
      Fm.compacted_instructions(nil, "Summary body").should eq "Conversation summary:\nSummary body"
      Fm.compacted_instructions("You are helpful.", "Summary body").should eq "You are helpful.\n\nConversation summary:\nSummary body"
    end

    it "chunks whole lines by byte budget, including blank lines and CRLF" do
      chunks = [] of String
      Fm.each_transcript_chunk("한\r\n\nA\nlonger\n  B ", 5, 1) { |chunk| chunks << chunk }
      chunks.should eq ["한", "A", "longer", "B"]
    end

    it "keeps leading whitespace on intermediate chunks and skips blank transcripts" do
      chunks = [] of String
      Fm.each_transcript_chunk(" \t\n　", 1, 1) { |chunk| chunks << chunk }
      chunks.should be_empty
      Fm.each_transcript_chunk("\n a\nb\n\n", 2, 2) { |chunk| chunks << chunk }
      chunks.should eq ["\n a", "b"]
    end

    it "extracts transcript text" do
      json = %([{"role":"user","content":"Hello"},{"role":"assistant","content":"Hi there"}])
      text = Fm.transcript_to_text(json)
      text.should contain("user: Hello")
      text.should contain("assistant: Hi there")
    end

    it "computes context usage from transcript" do
      json = %([{"role":"user","content":"Hello world"}])
      limit = Fm::ContextLimit.new(max_tokens: 100, reserved_response_tokens: 20)
      usage = Fm.context_usage_from_transcript(json, limit)
      usage.max_tokens.should eq 100
      usage.reserved_response_tokens.should eq 20
      usage.available_tokens.should eq 80
      usage.over_limit?.should be_false
    end

    it "detects over_limit context usage" do
      long_content = "x" * 1000
      json = %([{"role":"user","content":"#{long_content}"}])
      limit = Fm::ContextLimit.new(max_tokens: 10, reserved_response_tokens: 2, chars_per_token: 1)
      usage = Fm.context_usage_from_transcript(json, limit)
      usage.over_limit?.should be_true
      usage.utilization.should be > 1.0
    end

    it "creates ContextLimit with custom values" do
      limit = Fm::ContextLimit.new(max_tokens: 2048, reserved_response_tokens: 256, chars_per_token: 2)
      limit.max_tokens.should eq 2048
      limit.reserved_response_tokens.should eq 256
      limit.chars_per_token.should eq 2
    end

    it "preserves empty lines and emits the role once before nested messages" do
      json = %([{"text":""},{"role":"user","text":"second","content":"first","prompt":{"text":"third"}},{"response":""}])
      Fm.transcript_to_text(json).should eq("\nuser: first\nsecond\nthird\n")
      Fm.transcript_to_text(%({"text":""})).should eq("")
    end

    it "handles transcript_to_text with empty array" do
      text = Fm.transcript_to_text("[]")
      text.should eq "[]"
    end

    it "handles transcript_to_text with nested structure" do
      json = %({"messages":[{"role":"user","content":"Hi"}],"instructions":"Be nice"})
      text = Fm.transcript_to_text(json)
      text.should contain("Be nice")
      text.should contain("user: Hi")
    end

    it "handles transcript_to_text with text field" do
      json = %([{"text":"Plain text entry"}])
      text = Fm.transcript_to_text(json)
      text.should contain("Plain text entry")
    end

    it "estimates tokens with edge cases" do
      Fm.estimate_tokens("a", 1).should eq 1
      Fm.estimate_tokens("abc", 1).should eq 3
      Fm.estimate_tokens("a", 0).should eq 1 # chars_per_token clamped to 1
    end
  end

  describe Fm::CompactionConfig do
    it "has sensible defaults" do
      config = Fm::CompactionConfig.new
      config.chunk_tokens.should eq 800
      config.max_summary_tokens.should eq 400
      config.chars_per_token.should eq 4
      config.instructions.should contain("Summarize")
    end

    it "accepts custom values" do
      opts = Fm::GenerationOptions.new(temperature: 0.5)
      config = Fm::CompactionConfig.new(
        chunk_tokens: 500,
        max_summary_tokens: 200,
        instructions: "Custom instructions",
        summary_options: opts,
        chars_per_token: 2
      )
      config.chunk_tokens.should eq 500
      config.max_summary_tokens.should eq 200
      config.instructions.should eq "Custom instructions"
      config.chars_per_token.should eq 2
    end
  end

  describe Fm::ContextUsage do
    it "computes utilization correctly at boundary" do
      json = %([{"role":"user","content":"Hello"}])
      limit = Fm::ContextLimit.new(max_tokens: 10, reserved_response_tokens: 0, chars_per_token: 4)
      usage = Fm.context_usage_from_transcript(json, limit)
      usage.utilization.should be <= 1.0
      usage.over_limit?.should be_false
    end

    it "handles zero max_tokens" do
      json = %([{"role":"user","content":"Hi"}])
      limit = Fm::ContextLimit.new(max_tokens: 0, reserved_response_tokens: 0)
      usage = Fm.context_usage_from_transcript(json, limit)
      usage.utilization.should eq 0.0_f32
      usage.available_tokens.should eq 0
      usage.over_limit?.should be_true
    end
  end

  describe Fm::Tool do
    it "serializes multiple tools to JSON" do
      tool1 = TestTool.new
      tools = [tool1, tool1] of Fm::Tool
      json = Fm::Tool.tools_to_json(tools)
      parsed = JSON.parse(json)
      parsed.as_a.size.should eq 2
    end
  end

  describe Fm::ToolOutput do
    it "handles empty string content" do
      output = Fm::ToolOutput.new("")
      output.content.should eq ""
    end

    it "handles complex JSON content" do
      json = JSON.parse(%({"items":[1,2,3],"nested":{"key":"val"}}))
      output = Fm::ToolOutput.new(json: json)
      parsed = JSON.parse(output.content)
      parsed["items"].as_a.size.should eq 3
    end
  end

  describe "ModelAvailability enum" do
    it "has all expected values" do
      Fm::ModelAvailability::Available.value.should eq 0
      Fm::ModelAvailability::DeviceNotEligible.value.should eq 1
      Fm::ModelAvailability::AppleIntelligenceNotEnabled.value.should eq 2
      Fm::ModelAvailability::ModelNotReady.value.should eq 3
      Fm::ModelAvailability::Unknown.value.should eq 4
    end
  end

  describe "SystemLanguageModel::TOKEN_USAGE_UNAVAILABLE" do
    it "is the documented -2 sentinel as Int64" do
      Fm::SystemLanguageModel::TOKEN_USAGE_UNAVAILABLE.should eq(-2_i64)
      Fm::SystemLanguageModel::TOKEN_USAGE_UNAVAILABLE.should be_a(Int64)
    end
  end

  describe Fm::Generable do
    it "generates JSON schema" do
      schema = TestPerson.json_schema
      schema["type"].as_s.should eq "object"
      props = schema["properties"].as_h
      props["name"]["type"].as_s.should eq "string"
      props["age"]["type"].as_s.should eq "integer"
      props["active"]["type"].as_s.should eq "boolean"
      required = schema["required"].as_a.map(&.as_s)
      required.should contain("name")
      required.should contain("age")
      required.should contain("active")
    end

    it "handles optional, float, and array types" do
      schema = TestWithOptional.json_schema
      props = schema["properties"].as_h
      props["name"]["type"].as_s.should eq "string"
      props["nickname"]["type"].as_s.should eq "string"
      props["score"]["type"].as_s.should eq "number"
      props["tags"]["type"].as_s.should eq "array"
      props["tags"]["items"]["type"].as_s.should eq "string"

      required = schema["required"].as_a.map(&.as_s)
      required.should contain("name")
      required.should contain("score")
      required.should contain("tags")
      required.should_not contain("nickname")
    end

    it "spells a recursive type as a $ref instead of recursing forever" do
      schema = TestTreeNode.json_schema
      schema["title"].as_s.should eq "TestTreeNode"
      props = schema["properties"].as_h
      props["children"]["items"].should eq JSON.parse(%({"$ref":"#"}))
      props["parent"].should eq JSON.parse(%({"$ref":"#"}))
      schema["$defs"]?.should be_nil
    end

    it "references a recursive type nested under another type through $defs" do
      schema = TestForest.json_schema
      tree = schema["properties"]["trees"]["items"]
      tree["title"].as_s.should eq "TestTreeNode"
      tree["properties"]["children"]["items"]["$ref"].as_s.should eq "#/$defs/TestTreeNode"
      schema["$defs"]["TestTreeNode"].should eq tree
    end

    it "uses a nested type's own json_schema override" do
      total = TestOrder.json_schema["properties"]["total"]
      total["properties"]["cents"]["minimum"].should eq 0
    end

    it "titles each generic instantiation distinctly" do
      # FoundationModels merges nodes that share a title, so a shared
      # `TestWrap(T)` made `word.value` an integer.
      props = TestWrapPair.json_schema["properties"].as_h
      props["number"]["title"].as_s.should eq "TestWrap(Int32)"
      props["word"]["title"].as_s.should eq "TestWrap(String)"
      props["word"]["properties"]["value"]["type"].as_s.should eq "string"
    end

    it "handles nested Generable types" do
      schema = TestNested.json_schema
      props = schema["properties"].as_h
      props["label"]["type"].as_s.should eq "string"
      person_schema = props["person"]
      person_schema["type"].as_s.should eq "object"
      person_schema["properties"]["name"]["type"].as_s.should eq "string"
    end

    it "respects JSON::Field annotations" do
      schema = TestWithJsonField.json_schema
      props = schema["properties"].as_h
      props.has_key?("full_name").should be_true
      props.has_key?("name").should be_false
      props.has_key?("internal_id").should be_false
    end

    it "applies Guide any_of constraint" do
      schema = TestWithGuide.json_schema
      props = schema["properties"].as_h
      enum_values = props["rating"]["enum"].as_a.map(&.as_s)
      enum_values.should eq ["G", "PG", "PG-13", "R", "NC-17"]
    end

    it "applies Guide minimum/maximum constraints" do
      schema = TestWithGuide.json_schema
      props = schema["properties"].as_h
      props["score"]["minimum"].as_i.should eq 0
      props["score"]["maximum"].as_i.should eq 10
    end

    # Regression: `ivar.annotation` returns only the last matching annotation,
    # so stacking several `Fm::Guide`s — the pattern the docs demonstrate for
    # combining a description with an `any_of` — silently discarded every
    # annotation but the final one.
    it "applies every stacked Guide annotation" do
      props = TestWithStackedGuides.json_schema["properties"].as_h
      level = props["log_level"]
      level["description"].as_s.should eq "Log level setting"
      level["enum"].as_a.map(&.as_s).should eq ["debug", "info", "warn", "error"]
    end

    it "merges constraints spread across three Guide annotations" do
      priority = TestWithStackedGuides.json_schema["properties"].as_h["priority"]
      priority["minimum"].as_i.should eq 1
      priority["maximum"].as_i.should eq 10
      priority["description"].as_s.should eq "Priority"
    end

    it "lets the last Guide win when two set the same option" do
      props = TestWithStackedGuides.json_schema["properties"].as_h
      props["last_wins"]["minimum"].as_i.should eq 5
    end

    # Regression: numeric bounds were funnelled through `.to_i64`, so
    # `minimum: 0.5` became `0` (a wider bound than asked for) and
    # `maximum: 9.5` became `9` (rejecting values the struct accepts).
    it "preserves fractional Guide minimum/maximum constraints" do
      props = TestWithFloatGuide.json_schema["properties"].as_h
      props["score"]["minimum"].as_f.should eq 0.5
      props["score"]["maximum"].as_f.should eq 9.5
    end

    it "keeps integral Guide bounds as integers" do
      props = TestWithFloatGuide.json_schema["properties"].as_h
      props["zero"]["minimum"].raw.should be_a(Int64)
      props["zero"]["minimum"].as_i.should eq 0
      props["zero"]["maximum"].as_i.should eq 0
    end

    it "emits zero-valued Guide item counts" do
      props = TestWithFloatGuide.json_schema["properties"].as_h
      props["nothing"]["minItems"].as_i.should eq 0
      props["nothing"]["maxItems"].as_i.should eq 0
    end

    it "applies Guide pattern constraint" do
      schema = TestWithGuide.json_schema
      props = schema["properties"].as_h
      props["title"]["pattern"].as_s.should eq "^[A-Z]"
    end

    it "applies Guide min_items/max_items constraints" do
      schema = TestWithGuide.json_schema
      props = schema["properties"].as_h
      props["genres"]["minItems"].as_i.should eq 1
      props["genres"]["maxItems"].as_i.should eq 5
    end

    it "applies Guide count constraint" do
      schema = TestWithGuide.json_schema
      props = schema["properties"].as_h
      props["top_three"]["minItems"].as_i.should eq 3
      props["top_three"]["maxItems"].as_i.should eq 3
    end

    it "applies Guide constant constraint" do
      schema = TestWithGuide.json_schema
      props = schema["properties"].as_h
      props["kind"]["const"].as_s.should eq "movie"
    end

    it "applies Guide description" do
      schema = TestWithGuide.json_schema
      props = schema["properties"].as_h
      props["year"]["description"].as_s.should eq "Release year of the movie"
    end
  end

  describe "granular generation errors" do
    it "creates ExceededContextWindowSizeError" do
      err = Fm::ExceededContextWindowSizeError.new("too long")
      err.message.should eq "too long"
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates GuardrailViolationError" do
      err = Fm::GuardrailViolationError.new("unsafe content")
      err.message.should eq "unsafe content"
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates RateLimitedError" do
      err = Fm::RateLimitedError.new("slow down")
      err.message.should eq "slow down"
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates RefusalError" do
      err = Fm::RefusalError.new("refused")
      err.message.should eq "refused"
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates ConcurrentRequestsError" do
      err = Fm::ConcurrentRequestsError.new("busy")
      err.message.should eq "busy"
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates AssetsUnavailableError" do
      err = Fm::AssetsUnavailableError.new("downloading")
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates UnsupportedGuideError" do
      err = Fm::UnsupportedGuideError.new("bad guide")
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates UnsupportedLanguageOrLocaleError" do
      err = Fm::UnsupportedLanguageOrLocaleError.new("unsupported")
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates DecodingFailureError" do
      err = Fm::DecodingFailureError.new("decode failed")
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates InvalidGenerationSchemaError" do
      err = Fm::InvalidGenerationSchemaError.new("bad schema")
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "creates macOS 27 generation errors" do
      errors = [
        Fm::UnsupportedCapabilityError.new("unsupported capability"),
        Fm::UnsupportedTranscriptContentError.new("unsupported content"),
        Fm::TranscriptMutationWhileRespondingError.new("transcript changed"),
      ]
      errors.each(&.is_a?(Fm::GenerationError).should(be_true))
    end
  end

  describe "UseCase enum" do
    it "has expected values" do
      Fm::UseCase::General.value.should eq 0
      Fm::UseCase::ContentTagging.value.should eq 1
    end
  end

  describe "Guardrails enum" do
    it "has expected values" do
      Fm::Guardrails::Default.value.should eq 0
      Fm::Guardrails::PermissiveContentTransformations.value.should eq 1
    end
  end

  describe "Generable advanced types" do
    it "generates Hash schema with additionalProperties" do
      schema = TestWithHash.json_schema
      props = schema["properties"].as_h
      meta = props["metadata"]
      meta["type"].as_s.should eq "object"
      meta["additionalProperties"]["type"].as_s.should eq "string"
    end

    it "generates Enum schema with string enum values" do
      schema = TestWithEnum.json_schema
      props = schema["properties"].as_h
      color = props["color"]
      color["type"].as_s.should eq "string"
      values = color["enum"].as_a.map(&.as_s)
      values.should eq ["red", "green", "blue"]
    end

    # Regression: a `@[Flags]` enum was described as a plain string enum even
    # though `JSON::Serializable` reads and writes it as an array of member
    # names, so structured generation could never decode the model's output.
    # The synthesized `None`/`All` members were advertised as values too.
    it "generates an array schema for a Flags enum" do
      props = TestWithFlagsEnum.json_schema["properties"].as_h
      perms = props["permissions"]
      perms["type"].as_s.should eq "array"
      values = perms["items"]["enum"].as_a.map(&.as_s)
      values.should eq ["read", "write", "execute"]
    end

    it "omits the synthesized None/All members of a Flags enum" do
      props = TestWithFlagsEnum.json_schema["properties"].as_h
      values = props["permissions"]["items"]["enum"].as_a.map(&.as_s)
      values.should_not contain("none")
      values.should_not contain("all")
    end

    it "generates a Flags enum schema that matches its JSON serialization" do
      props = TestWithFlagsEnum.json_schema["properties"].as_h
      serialized = JSON.parse((TestPermission::Read | TestPermission::Write).to_json)
      serialized.as_a.map(&.as_s).should eq ["read", "write"]
      props["permissions"]["type"].as_s.should eq "array"
      allowed = props["permissions"]["items"]["enum"].as_a.map(&.as_s)
      serialized.as_a.each { |v| allowed.should contain(v.as_s) }
    end

    it "generates Union schema with anyOf" do
      schema = TestWithUnion.json_schema
      props = schema["properties"].as_h
      val = props["value"]
      any_of = val["anyOf"].as_a
      any_of.size.should eq 2
      types = any_of.map(&.["type"].as_s)
      types.should contain("string")
      types.should contain("integer")
      val["oneOf"]?.should be_nil
    end

    # Regression: a nilable union kept only its first non-nil variant, so
    # `String | Int32 | Nil` was described as a bare integer and the model
    # was never allowed to return a string.
    it "keeps every non-nil variant of a nilable union" do
      schema = TestWithNilableUnion.json_schema
      props = schema["properties"].as_h
      any_of = props["value"]["anyOf"].as_a
      types = any_of.map(&.["type"].as_s)
      types.should contain("string")
      types.should contain("integer")
      any_of.size.should eq 2
    end

    it "excludes a nilable union from required" do
      schema = TestWithNilableUnion.json_schema
      schema["required"].as_a.should be_empty
    end

    it "still describes a single-variant nilable type by its non-nil shape" do
      props = TestWithOptional.json_schema["properties"].as_h
      props["nickname"]["type"].as_s.should eq "string"
      props["nickname"]["anyOf"]?.should be_nil
    end

    it "generates integer schema for all integer types" do
      schema = TestWithAllInts.json_schema
      props = schema["properties"].as_h
      %w[i8 i16 i64 u8 u16 u32 u64].each do |field|
        props[field]["type"].as_s.should eq "integer"
      end
    end

    it "generates number schema for Float32" do
      schema = TestWithFloat32.json_schema
      props = schema["properties"].as_h
      props["score"]["type"].as_s.should eq "number"
    end

    it "excludes fields with default values from required" do
      schema = TestWithDefault.json_schema
      required = schema["required"].as_a.map(&.as_s)
      required.should contain("name")
      required.should_not contain("label")
    end

    it "serializes json_schema to valid JSON" do
      schema = TestPerson.json_schema
      json_str = schema.to_json
      parsed = JSON.parse(json_str)
      parsed["type"].as_s.should eq "object"
    end

    it "raises UnsupportedSchemaTypeError for unsupported field types instead of silently defaulting to string" do
      ex = expect_raises(Fm::UnsupportedSchemaTypeError) do
        TestWithUnsupportedType.json_schema
      end
      ex.type_name.should contain("Time")
      ex.message.not_nil!.should contain("Time")
    end
  end

  describe "error hierarchy" do
    it "all GenerationError subclasses inherit from Error" do
      errors = [
        Fm::ExceededContextWindowSizeError.new("test"),
        Fm::AssetsUnavailableError.new("test"),
        Fm::GuardrailViolationError.new("test"),
        Fm::UnsupportedGuideError.new("test"),
        Fm::UnsupportedLanguageOrLocaleError.new("test"),
        Fm::DecodingFailureError.new("test"),
        Fm::RateLimitedError.new("test"),
        Fm::ConcurrentRequestsError.new("test"),
        Fm::RefusalError.new("test"),
        Fm::InvalidGenerationSchemaError.new("test"),
        Fm::UnsupportedCapabilityError.new("test"),
        Fm::UnsupportedTranscriptContentError.new("test"),
        Fm::TranscriptMutationWhileRespondingError.new("test"),
      ]
      errors.each do |err|
        err.is_a?(Fm::GenerationError).should be_true
        err.is_a?(Fm::Error).should be_true
        err.is_a?(Exception).should be_true
      end
    end

    it "ToolCallError inherits from Error not GenerationError" do
      err = Fm::ToolCallError.new("tool", "msg")
      err.is_a?(Fm::Error).should be_true
      err.is_a?(Fm::GenerationError).should be_false
    end

    it "ToolCallError without arguments_json" do
      err = Fm::ToolCallError.new("myTool", "failed")
      err.tool_name.should eq "myTool"
      err.arguments_json.should be_nil
      err.message.should eq "Tool 'myTool' failed: failed"
    end

    it "TimeoutError inherits from Error not GenerationError" do
      err = Fm::TimeoutError.new("timed out")
      err.is_a?(Fm::Error).should be_true
      err.is_a?(Fm::GenerationError).should be_false
    end

    it "InternalError inherits from Error not GenerationError" do
      err = Fm::InternalError.new("internal")
      err.is_a?(Fm::Error).should be_true
      err.is_a?(Fm::GenerationError).should be_false
    end
  end

  describe "make_error_ptr" do
    it "allocates a null pointer" do
      ptr = Fm.make_error_ptr
      ptr.value.null?.should be_true
    end
  end

  describe "ToolResult JSON serialization" do
    it "success result omits error field" do
      output = Fm::ToolOutput.new("ok")
      result = Fm::ToolResult.success(output)
      json = result.to_json
      parsed = JSON.parse(json)
      parsed["success"].as_bool.should be_true
      parsed["content"].as_s.should eq "ok"
      parsed["error"]?.should be_nil
    end

    it "error result omits content field" do
      result = Fm::ToolResult.error("fail")
      json = result.to_json
      parsed = JSON.parse(json)
      parsed["success"].as_bool.should be_false
      parsed["error"].as_s.should eq "fail"
      parsed["content"]?.should be_nil
    end

    it "ToolResult can be constructed directly" do
      result = Fm::ToolResult.new(success: true, content: "data", error: nil)
      result.success.should be_true
      result.content.should eq "data"
      result.error.should be_nil
    end
  end

  describe "context utilities (advanced)" do
    it "transcript_to_text with prompt and response fields" do
      json = %({"prompt":"What is 2+2?","response":"4"})
      text = Fm.transcript_to_text(json)
      text.should contain("What is 2+2?")
      text.should contain("4")
    end

    it "transcript_to_text with deeply nested messages" do
      json = %({"conversation":{"messages":[{"role":"user","content":"Deep nested"}]}})
      text = Fm.transcript_to_text(json)
      text.should contain("user: Deep nested")
    end

    it "transcript_to_text with role but no content falls back to text fields" do
      json = %([{"role":"system"},{"text":"fallback text"}])
      text = Fm.transcript_to_text(json)
      text.should contain("fallback text")
    end

    it "transcript_to_text returns raw json for non-array non-object primitives" do
      json = %("just a string")
      text = Fm.transcript_to_text(json)
      text.should eq %("just a string")
    end

    it "handles large transcript for context_usage" do
      messages = (1..50).map { |i| %({"role":"user","content":"Message number #{i} with some padding text"}) }
      json = "[#{messages.join(",")}]"
      limit = Fm::ContextLimit.new(max_tokens: 100, reserved_response_tokens: 10, chars_per_token: 4)
      usage = Fm.context_usage_from_transcript(json, limit)
      usage.estimated_tokens.should be > 50
      usage.over_limit?.should be_true
    end

    it "context_usage with all reserved tokens" do
      json = %([{"role":"user","content":"Hi"}])
      limit = Fm::ContextLimit.new(max_tokens: 100, reserved_response_tokens: 100, chars_per_token: 4)
      usage = Fm.context_usage_from_transcript(json, limit)
      usage.available_tokens.should eq 0
      usage.over_limit?.should be_true
    end

    it "context_usage with reserved exceeding max" do
      json = %([{"role":"user","content":"Hi"}])
      limit = Fm::ContextLimit.new(max_tokens: 10, reserved_response_tokens: 20, chars_per_token: 4)
      usage = Fm.context_usage_from_transcript(json, limit)
      usage.available_tokens.should eq 0 # clamped to 0
    end

    it "compacted_instructions with whitespace-only inputs" do
      Fm.compacted_instructions("  ", "  ").should be_nil
      Fm.compacted_instructions("  ", "summary").should eq "Conversation summary:\nsummary"
      Fm.compacted_instructions("base", "  ").should eq "base"
    end

    # Regression: `content` / `text` were skipped during the recursive walk
    # whether or not this frame had consumed them as strings. FoundationModels
    # nests message segments under those keys, so every nested segment's text
    # was dropped — under-counting tokens and feeding compaction a transcript
    # with the actual conversation missing.
    it "extracts text nested under a content array" do
      json = %({"transcript":{"entries":[{"role":"user","content":[{"text":"nested prompt"}]}]}})
      text = Fm.transcript_to_text(json)
      text.should contain("nested prompt")
    end

    it "extracts text nested under a text object" do
      json = %({"summary":{"text":{"value":"nested value"}}})
      Fm.transcript_to_text(json).should contain("nested value")
    end

    it "keeps sibling entries when one nests its content" do
      json = %({"transcript":{"entries":[
        {"role":"user","contents":[{"text":"flat entry"}]},
        {"role":"assistant","content":[{"text":"nested entry"}]}
      ]}})
      text = Fm.transcript_to_text(json)
      text.should contain("flat entry")
      text.should contain("nested entry")
    end

    it "counts nested transcript text toward the token estimate" do
      nested = %({"transcript":{"entries":[{"role":"user","content":[{"text":"#{"x" * 400}"}]}]}})
      limit = Fm::ContextLimit.new(max_tokens: 100, reserved_response_tokens: 0, chars_per_token: 4)
      usage = Fm.context_usage_from_transcript(nested, limit)
      # 400 chars of payload at 4 chars/token ≈ 100 tokens; the raw-JSON
      # fallback would have been counted instead had extraction found nothing.
      usage.estimated_tokens.should be >= 100
      Fm.transcript_to_text(nested).should_not contain("entries")
    end

    it "still prefers the role-prefixed form for string content" do
      json = %([{"role":"user","content":"Hello"}])
      Fm.transcript_to_text(json).should eq "user: Hello"
    end

    it "uses text as the role's content when content is absent" do
      json = %([{"role":"user","text":"via text"}])
      Fm.transcript_to_text(json).should eq "user: via text"
    end

    it "estimate_tokens with single char per token" do
      Fm.estimate_tokens("hello", 1).should eq 5
    end

    # Regression: malformed transcript JSON must not raise; the raw
    # string is returned and downstream estimators degrade gracefully.
    it "transcript_to_text returns raw json for malformed input" do
      malformed = "not json{ broken"
      Fm.transcript_to_text(malformed).should eq malformed
    end

    it "context_usage_from_transcript does not raise on malformed JSON" do
      limit = Fm::ContextLimit.new(max_tokens: 100, reserved_response_tokens: 10, chars_per_token: 4)
      usage = Fm.context_usage_from_transcript("not json{ broken", limit)
      usage.max_tokens.should eq 100
      usage.estimated_tokens.should be >= 0
    end

    it "context_usage_from_transcript accepts a malformed Transcript without raising" do
      limit = Fm::ContextLimit.new(max_tokens: 100, reserved_response_tokens: 10, chars_per_token: 4)
      transcript = Fm::Transcript.new("not json{ broken")
      usage = Fm.context_usage_from_transcript(transcript, limit)
      usage.max_tokens.should eq 100
    end

    it "estimate_tokens with large chars_per_token" do
      Fm.estimate_tokens("hello", 100).should eq 1
    end

    it "ContextUsage can be constructed directly" do
      usage = Fm::ContextUsage.new(
        estimated_tokens: 500_i32,
        max_tokens: 4096_i32,
        reserved_response_tokens: 512_i32,
        available_tokens: 3584_i32,
        utilization: 0.122_f32,
        over_limit: false,
      )
      usage.estimated_tokens.should eq 500
      usage.max_tokens.should eq 4096
      usage.reserved_response_tokens.should eq 512
      usage.available_tokens.should eq 3584
      usage.over_limit?.should be_false
    end
  end

  describe "GenerationOptions (advanced)" do
    it "serializes all parameters together" do
      mode = Fm::SamplingMode.random(top: 20, seed: 55_u64)
      opts = Fm::GenerationOptions.new(
        temperature: 0.9,
        sampling_mode: mode,
        max_response_tokens: 256_u32,
      )
      json = opts.to_json
      json.should contain("0.9")
      json.should contain(%("top":20))
      json.should contain(%("seed":55))
      json.should contain(%("maximumResponseTokens":256))
    end

    # Regression: a bare `seed` was serialized as a top-level `{"seed":N}` with
    # no `sampling` object. The Swift decoder only reads a seed from inside
    # `sampling`, so the seed was dropped and output stayed non-deterministic —
    # exactly the opposite of what `GenerationOptions.new(seed:)` documents.
    it "carries a bare seed inside a seeded sampling mode" do
      opts = Fm::GenerationOptions.new(seed: 42_u64)
      parsed = JSON.parse(opts.to_json)
      sampling = parsed["sampling"]
      sampling["mode"].as_s.should eq "random"
      sampling["seed"].as_i.should eq 42
      sampling["probabilityThreshold"].as_f.should eq 1.0
    end

    it "does not duplicate a bare seed at the top level" do
      json = Fm::GenerationOptions.new(seed: 42_u64).to_json
      json.scan(/"seed"/).size.should eq 1
    end

    it "gives a seed-only SamplingMode a mode the framework can seed" do
      opts = Fm::GenerationOptions.new(sampling_mode: Fm::SamplingMode.random(seed: 7_u64))
      sampling = JSON.parse(opts.to_json)["sampling"]
      sampling["seed"].as_i.should eq 7
      sampling["probabilityThreshold"].as_f.should eq 1.0
    end

    it "pairs a top-level seed with plain random sampling" do
      opts = Fm::GenerationOptions.new(sampling: Fm::Sampling::Random, seed: 99_u64)
      parsed = JSON.parse(opts.to_json)
      parsed["sampling"]["probabilityThreshold"].as_f.should eq 1.0
      parsed["seed"].as_i.should eq 99
    end

    it "leaves an unseeded sampling mode untruncated" do
      parsed = JSON.parse(Fm::GenerationOptions.new(sampling: Fm::Sampling::Random).to_json)
      parsed["sampling"]["mode"].as_s.should eq "random"
      parsed["sampling"]["probabilityThreshold"]?.should be_nil
      parsed["sampling"]["seed"]?.should be_nil
    end

    it "does not add a threshold to greedy sampling" do
      opts = Fm::GenerationOptions.new(sampling: Fm::Sampling::Greedy, seed: 5_u64)
      parsed = JSON.parse(opts.to_json)
      parsed["sampling"]["mode"].as_s.should eq "greedy"
      parsed["sampling"]["probabilityThreshold"]?.should be_nil
    end

    it "keeps an explicit top-k over the seed fallback" do
      opts = Fm::GenerationOptions.new(sampling_mode: Fm::SamplingMode.random(top: 10, seed: 3_u64))
      parsed = JSON.parse(opts.to_json)
      parsed["sampling"]["top"].as_i.should eq 10
      parsed["sampling"]["probabilityThreshold"]?.should be_nil
      parsed["sampling"]["seed"].as_i.should eq 3
    end

    it "effective_sampling_mode returns nil when nothing set" do
      opts = Fm::GenerationOptions.default
      opts.effective_sampling_mode.should be_nil
    end

    it "serializes only temperature" do
      opts = Fm::GenerationOptions.new(temperature: 1.5)
      json = opts.to_json
      parsed = JSON.parse(json)
      parsed["temperature"].as_f.should eq 1.5
      parsed["sampling"]?.should be_nil
      parsed["maximumResponseTokens"]?.should be_nil
    end

    it "serializes only max_response_tokens" do
      opts = Fm::GenerationOptions.new(max_response_tokens: 1024_u32)
      json = opts.to_json
      parsed = JSON.parse(json)
      parsed["maximumResponseTokens"].as_i.should eq 1024
      parsed["temperature"]?.should be_nil
    end

    it "serializes random sampling with probability_threshold" do
      mode = Fm::SamplingMode.random(probability_threshold: 0.95)
      opts = Fm::GenerationOptions.new(sampling_mode: mode)
      json = opts.to_json
      json.should contain(%("probabilityThreshold":0.95))
      json.should_not contain(%("top"))
    end
  end

  describe "Response" do
    it "handles empty content" do
      response = Fm::Response.new("")
      response.content.should eq ""
      response.to_s.should eq ""
    end

    it "handles multi-line content" do
      response = Fm::Response.new("line1\nline2\nline3")
      response.content.should eq "line1\nline2\nline3"
      io = IO::Memory.new
      response.to_s(io)
      io.to_s.should eq "line1\nline2\nline3"
    end

    it "handles unicode content" do
      response = Fm::Response.new("안녕하세요 🌍")
      response.content.should eq "안녕하세요 🌍"
    end
  end

  describe "Tool edge cases" do
    it "serializes empty tools array" do
      tools = [] of Fm::Tool
      json = Fm::Tool.tools_to_json(tools)
      parsed = JSON.parse(json)
      parsed.as_a.size.should eq 0
    end

    it "tool call with missing key returns KeyError" do
      tool = TestTool.new
      args = JSON.parse(%({}))
      expect_raises(KeyError) do
        tool.call(args)
      end
    end
  end

  describe "CompactionConfig" do
    it "default summary_options has expected temperature" do
      config = Fm::CompactionConfig.new
      json = config.summary_options.to_json
      json.should contain("0.2")
      json.should contain("256")
    end
  end

  describe "Sampling enum" do
    it "has expected values" do
      Fm::Sampling::Random.value.should eq 0
      Fm::Sampling::Greedy.value.should eq 1
    end
  end

  describe "DEFAULT_CONTEXT_TOKENS" do
    it "equals 4096" do
      Fm::DEFAULT_CONTEXT_TOKENS.should eq 4096
    end
  end

  describe "GenerationOptions validation" do
    it "raises when temperature is negative" do
      expect_raises(ArgumentError, "temperature must be between 0.0 and 2.0") do
        Fm::GenerationOptions.new(temperature: -0.1)
      end
    end

    it "raises when temperature exceeds 2.0" do
      expect_raises(ArgumentError, "temperature must be between 0.0 and 2.0") do
        Fm::GenerationOptions.new(temperature: 2.1)
      end
    end

    it "accepts temperature at boundaries" do
      Fm::GenerationOptions.new(temperature: 0.0).temperature.should eq 0.0
      Fm::GenerationOptions.new(temperature: 2.0).temperature.should eq 2.0
    end

    it "accepts nil temperature" do
      Fm::GenerationOptions.new(temperature: nil).temperature.should be_nil
    end
  end

  describe "SamplingMode validation" do
    it "raises when top is zero" do
      expect_raises(ArgumentError, "top must be positive") do
        Fm::SamplingMode.random(top: 0)
      end
    end

    it "raises when top is negative" do
      expect_raises(ArgumentError, "top must be positive") do
        Fm::SamplingMode.random(top: -1)
      end
    end

    it "raises when probability_threshold is negative" do
      expect_raises(ArgumentError, "probability_threshold must be between 0.0 and 1.0") do
        Fm::SamplingMode.random(probability_threshold: -0.1)
      end
    end

    it "raises when probability_threshold exceeds 1.0" do
      expect_raises(ArgumentError, "probability_threshold must be between 0.0 and 1.0") do
        Fm::SamplingMode.random(probability_threshold: 1.1)
      end
    end

    it "accepts probability_threshold at boundaries" do
      Fm::SamplingMode.random(probability_threshold: 0.0).probability_threshold.should eq 0.0
      Fm::SamplingMode.random(probability_threshold: 1.0).probability_threshold.should eq 1.0
    end

    it "accepts valid top value" do
      Fm::SamplingMode.random(top: 1).top.should eq 1
      Fm::SamplingMode.random(top: 100).top.should eq 100
    end
  end

  describe "CancelledError" do
    it "inherits from Error not GenerationError" do
      err = Fm::CancelledError.new("Operation cancelled")
      err.is_a?(Fm::Error).should be_true
      err.is_a?(Fm::GenerationError).should be_false
    end

    it "carries a message" do
      err = Fm::CancelledError.new("cancelled by user")
      err.message.should eq "cancelled by user"
    end
  end

  describe "Fm.error_from_stream" do
    it "maps cancelled code to CancelledError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::Cancelled.value, "cancelled")
      err.is_a?(Fm::CancelledError).should be_true
    end

    it "maps model_not_available to ModelNotAvailableError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::ModelNotAvailable.value, "not available")
      err.is_a?(Fm::ModelNotAvailableError).should be_true
    end

    it "maps invalid_input to InvalidInputError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::InvalidInput.value, "bad input")
      err.is_a?(Fm::InvalidInputError).should be_true
    end

    it "maps unknown to InternalError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::Unknown.value, "unknown")
      err.is_a?(Fm::InternalError).should be_true
    end

    it "maps timeout to TimeoutError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::Timeout.value, "timed out")
      err.is_a?(Fm::TimeoutError).should be_true
    end

    it "maps tool_call to ToolCallError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::ToolCall.value, "tool failed")
      err.is_a?(Fm::ToolCallError).should be_true
    end

    it "maps exceeded_context_window_size to ExceededContextWindowSizeError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::ExceededContextWindowSize.value, "too long")
      err.is_a?(Fm::ExceededContextWindowSizeError).should be_true
    end

    it "maps guardrail_violation to GuardrailViolationError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::GuardrailViolation.value, "violation")
      err.is_a?(Fm::GuardrailViolationError).should be_true
    end

    it "maps rate_limited to RateLimitedError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::RateLimited.value, "slow down")
      err.is_a?(Fm::RateLimitedError).should be_true
    end

    it "maps concurrent_requests to ConcurrentRequestsError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::ConcurrentRequests.value, "busy")
      err.is_a?(Fm::ConcurrentRequestsError).should be_true
    end

    it "maps refusal to RefusalError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::Refusal.value, "refused")
      err.is_a?(Fm::RefusalError).should be_true
    end

    it "maps invalid_generation_schema to InvalidGenerationSchemaError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::InvalidGenerationSchema.value, "bad schema")
      err.is_a?(Fm::InvalidGenerationSchemaError).should be_true
    end

    it "maps assets_unavailable to AssetsUnavailableError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::AssetsUnavailable.value, "downloading")
      err.is_a?(Fm::AssetsUnavailableError).should be_true
    end

    it "maps unsupported_guide to UnsupportedGuideError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::UnsupportedGuide.value, "bad guide")
      err.is_a?(Fm::UnsupportedGuideError).should be_true
    end

    it "maps unsupported_language_or_locale to UnsupportedLanguageOrLocaleError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::UnsupportedLanguageOrLocale.value, "unsupported")
      err.is_a?(Fm::UnsupportedLanguageOrLocaleError).should be_true
    end

    it "maps decoding_failure to DecodingFailureError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::DecodingFailure.value, "decode failed")
      err.is_a?(Fm::DecodingFailureError).should be_true
    end

    it "maps macOS 27 error codes to typed errors" do
      mappings = {
        Fm::GenerationErrorCode::UnsupportedCapability             => Fm::UnsupportedCapabilityError,
        Fm::GenerationErrorCode::UnsupportedTranscriptContent      => Fm::UnsupportedTranscriptContentError,
        Fm::GenerationErrorCode::TranscriptMutationWhileResponding => Fm::TranscriptMutationWhileRespondingError,
      }

      mappings.each do |code, error_class|
        Fm.error_from_stream(code.value, "test").class.should eq error_class
      end
    end

    it "preserves context-size details from macOS 27" do
      details = %({"version":1,"debugDescription":"context full","metadata":{"request":"abc"},"contextSize":8192,"tokenCount":9000})
      err = Fm.error_from_stream(
        Fm::GenerationErrorCode::ExceededContextWindowSize.value,
        "too long",
        details
      ).as(Fm::ExceededContextWindowSizeError)

      err.context_size.should eq 8192
      err.token_count.should eq 9000
      err.details.not_nil!["metadata"]["request"].as_s.should eq "abc"
    end

    it "exposes typed macOS 27 error details" do
      rate_limited = Fm.error_from_stream(
        Fm::GenerationErrorCode::RateLimited.value,
        "slow down",
        %({"version":1,"resetDate":"2026-09-19T12:34:56Z"})
      ).as(Fm::RateLimitedError)
      rate_limited.reset_date.should eq Time.utc(2026, 9, 19, 12, 34, 56)

      capability = Fm.error_from_stream(
        Fm::GenerationErrorCode::UnsupportedCapability.value,
        "unsupported",
        %({"version":1,"capability":"guardrails"})
      ).as(Fm::UnsupportedCapabilityError)
      capability.capability.should eq "guardrails"

      guide = Fm.error_from_stream(
        Fm::GenerationErrorCode::UnsupportedGuide.value,
        "unsupported",
        %({"version":1,"schemaName":"Recipe"})
      ).as(Fm::UnsupportedGuideError)
      guide.schema_name.should eq "Recipe"

      language = Fm.error_from_stream(
        Fm::GenerationErrorCode::UnsupportedLanguageOrLocale.value,
        "unsupported",
        %({"version":1,"languageCode":"ko-KR"})
      ).as(Fm::UnsupportedLanguageOrLocaleError)
      language.language_code.should eq "ko-KR"
    end

    it "exposes decoding and transcript details" do
      decoding = Fm.error_from_stream(
        Fm::GenerationErrorCode::DecodingFailure.value,
        "decode failed",
        %({"version":1,"rawContent":"{bad","underlyingError":"Unexpected token"})
      ).as(Fm::DecodingFailureError)
      decoding.raw_content.should eq "{bad"
      decoding.underlying_error_message.should eq "Unexpected token"

      # The native side encodes the offending entries the same way
      # `Transcript#to_json` does, so they stay inspectable instead of
      # arriving as an opaque `String(describing:)` blob.
      transcript = Fm.error_from_stream(
        Fm::GenerationErrorCode::UnsupportedTranscriptContent.value,
        "unsupported",
        %q({"version":1,"unsupportedContent":[{"id":"entry-1","role":"response",) +
        %q("toolCalls":[{"id":"call-1","name":"search","arguments":"\"tides\""}]}]})
      ).as(Fm::UnsupportedTranscriptContentError)

      entries = transcript.unsupported_content.not_nil!
      entries.size.should eq 1
      entries[0]["role"].as_s.should eq "response"
      entries[0]["toolCalls"][0]["name"].as_s.should eq "search"
    end

    it "does not mask the original error when details JSON is malformed" do
      err = Fm.error_from_stream(
        Fm::GenerationErrorCode::RateLimited.value,
        "slow down",
        "{not json"
      )

      err.should be_a(Fm::RateLimitedError)
      err.message.should eq "slow down"
      err.details.should be_nil
    end

    it "maps generation to GenerationError" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::Generation.value, "generation error")
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "falls back to GenerationError for unrecognized codes" do
      err = Fm.error_from_stream(9999, "unknown code")
      err.is_a?(Fm::GenerationError).should be_true
    end

    it "produces a ToolCallError with an 'unknown' tool name when no tool context is given" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::ToolCall.value, "tool failed")
      err.is_a?(Fm::ToolCallError).should be_true
      err.as(Fm::ToolCallError).tool_name.should eq("unknown")
    end

    it "reads the tool name and arguments from the stream details" do
      err = Fm.error_from_stream(
        Fm::GenerationErrorCode::ToolCall.value,
        "tool failed",
        %({"toolName":"checkWeather","toolArguments":"{\\"location\\":\\"Tokyo\\"}"})
      ).as(Fm::ToolCallError)
      err.details.should be_nil
      err.tool_name.should eq("checkWeather")
      err.arguments_json.should eq(%({"location":"Tokyo"}))
      err.message.should eq("Tool 'checkWeather' failed: tool failed")
    end

    it "ignores non-object stream details for tool context" do
      err = Fm.error_from_stream(Fm::GenerationErrorCode::ToolCall.value, "tool failed", "[1]")
      err.as(Fm::ToolCallError).tool_name.should eq("unknown")
    end

    it "shares its code mapping with the FFI-pointer path via exception_for" do
      # Every known code maps to the same exception class through the shared
      # helper that both error_from_swift and error_from_stream delegate to.
      Fm::GenerationErrorCode.values.each do |code|
        next if code.unknown? # Unknown-default differs between the two callers.
        from_stream = Fm.error_from_stream(code.value, "msg")
        from_helper = Fm.exception_for(code, "msg")
        from_stream.class.should eq(from_helper.class)
      end
    end
  end

  describe "GenerationErrorCode" do
    it "has correct integer values for all codes" do
      Fm::GenerationErrorCode::Unknown.value.should eq 0
      Fm::GenerationErrorCode::ModelNotAvailable.value.should eq 1
      Fm::GenerationErrorCode::Generation.value.should eq 2
      Fm::GenerationErrorCode::Cancelled.value.should eq 3
      Fm::GenerationErrorCode::ToolCall.value.should eq 4
      Fm::GenerationErrorCode::InvalidInput.value.should eq 5
      Fm::GenerationErrorCode::Timeout.value.should eq 6
      Fm::GenerationErrorCode::ExceededContextWindowSize.value.should eq 7
      Fm::GenerationErrorCode::AssetsUnavailable.value.should eq 8
      Fm::GenerationErrorCode::GuardrailViolation.value.should eq 9
      Fm::GenerationErrorCode::UnsupportedGuide.value.should eq 10
      Fm::GenerationErrorCode::UnsupportedLanguageOrLocale.value.should eq 11
      Fm::GenerationErrorCode::DecodingFailure.value.should eq 12
      Fm::GenerationErrorCode::RateLimited.value.should eq 13
      Fm::GenerationErrorCode::ConcurrentRequests.value.should eq 14
      Fm::GenerationErrorCode::Refusal.value.should eq 15
      Fm::GenerationErrorCode::InvalidGenerationSchema.value.should eq 16
      Fm::GenerationErrorCode::UnsupportedCapability.value.should eq 17
      Fm::GenerationErrorCode::UnsupportedTranscriptContent.value.should eq 18
      Fm::GenerationErrorCode::TranscriptMutationWhileResponding.value.should eq 19
    end

    it "resolves from integer values" do
      Fm::GenerationErrorCode.from_value?(0).should eq Fm::GenerationErrorCode::Unknown
      Fm::GenerationErrorCode.from_value?(16).should eq Fm::GenerationErrorCode::InvalidGenerationSchema
      Fm::GenerationErrorCode.from_value?(19).should eq Fm::GenerationErrorCode::TranscriptMutationWhileResponding
      Fm::GenerationErrorCode.from_value?(99).should be_nil
    end
  end

  describe "Transcript" do
    it "creates from JSON string" do
      transcript = Fm::Transcript.new(%({"transcript":{"entries":[]}}))
      transcript.json.should eq %({"transcript":{"entries":[]}})
    end

    it "compares and hashes by its JSON, whether or not it has been parsed" do
      json = %({"transcript":{"entries":[{"role":"user","contents":[]}]}})
      read = Fm::Transcript.new(json)
      read.entries
      unread = Fm::Transcript.new(json)
      read.should eq unread
      read.hash.should eq unread.hash
      read.should_not eq Fm::Transcript.new(%({"transcript":{"entries":[]}}))

      pretty = Fm::Transcript.new(JSON.parse(json).to_pretty_json)
      pretty.should eq unread
      pretty.hash.should eq unread.hash
      Fm::Transcript.new("not json").should_not eq Fm::Transcript.new("also not json")
    end

    it "parses entries" do
      json = %({"transcript":{"entries":[{"role":"user","contents":[]}]}})
      transcript = Fm::Transcript.new(json)
      transcript.entries.size.should eq 1
      transcript.entries[0]["role"].as_s.should eq "user"
    end

    it "returns empty entries for missing transcript key" do
      transcript = Fm::Transcript.new(%({"other":"data"}))
      transcript.entries.should be_empty
    end

    it "returns empty entries for missing entries key" do
      transcript = Fm::Transcript.new(%({"transcript":{}}))
      transcript.entries.should be_empty
    end

    it "caches parsed JSON" do
      transcript = Fm::Transcript.new(%({"transcript":{"entries":[]}}))
      first = transcript.to_any
      second = transcript.to_any
      first.should eq second
    end

    it "reports size" do
      json = %({"transcript":{"entries":[{"role":"user"},{"role":"response"}]}})
      transcript = Fm::Transcript.new(json)
      transcript.size.should eq 2
    end

    it "reports empty?" do
      Fm::Transcript.new(%({"transcript":{"entries":[]}})).empty?.should be_true
      Fm::Transcript.new(%({"transcript":{"entries":[{"role":"user"}]}})).empty?.should be_false
    end

    it "iterates with each" do
      json = %({"transcript":{"entries":[{"role":"user"},{"role":"response"}]}})
      transcript = Fm::Transcript.new(json)
      roles = [] of String
      transcript.each { |entry| roles << entry["role"].as_s }
      roles.should eq ["user", "response"]
    end

    it "serializes to JSON" do
      original = %({"transcript":{"entries":[]}})
      transcript = Fm::Transcript.new(original)
      transcript.to_json.should eq original
    end

    it "writes to IO" do
      original = %({"key":"value"})
      transcript = Fm::Transcript.new(original)
      io = IO::Memory.new
      transcript.to_json(io)
      io.to_s.should eq original
    end

    it "creates from_json" do
      transcript = Fm::Transcript.from_json(%({"transcript":{"entries":[]}}))
      transcript.entries.should be_empty
    end

    # Regression: `Transcript` exposed `to_json`/`from_json` but had no
    # `to_json(JSON::Builder)` overload, so embedding one in any larger JSON
    # document — the obvious way to persist a session next to its metadata —
    # failed to compile.
    it "embeds in an enclosing JSON document" do
      transcript = Fm::Transcript.new(%({"transcript":{"entries":[{"role":"user"}]}}))
      json = {"label" => "chat-1", "transcript" => transcript}.to_json
      parsed = JSON.parse(json)
      parsed["label"].as_s.should eq "chat-1"
      parsed["transcript"]["transcript"]["entries"].as_a.size.should eq 1
    end

    it "embeds as JSON null when the transcript is malformed" do
      json = {"transcript" => Fm::Transcript.new("not json{")}.to_json
      # The enclosing document stays valid rather than inheriting the garbage.
      parsed = JSON.parse(json)
      parsed["transcript"].raw.should be_nil
    end

    it "round-trips through a JSON::Serializable holder" do
      original = %({"label":"chat-1","transcript":{"transcript":{"entries":[{"role":"user"}]}}})
      saved = TestSavedSession.from_json(original)
      saved.label.should eq "chat-1"
      saved.transcript.entries.size.should eq 1
      saved.transcript.entries[0]["role"].as_s.should eq "user"
      JSON.parse(saved.to_json).should eq JSON.parse(original)
    end

    it "keeps writing raw text to an IO" do
      original = %({"transcript":{"entries":[]}})
      io = IO::Memory.new
      Fm::Transcript.new(original).to_json(io)
      io.to_s.should eq original
    end

    # Regression: malformed JSON must not raise; to_any degrades to a
    # null JSON::Any and the value is cached for subsequent calls.
    it "returns null JSON::Any for malformed JSON without raising" do
      transcript = Fm::Transcript.new("not json{")
      first = transcript.to_any
      first.raw.should be_nil
      transcript.to_any.should eq first # cached value is reused
    end

    # Regression: accessors must degrade to empty on malformed JSON
    # rather than raising.
    it "degrades to empty entries for malformed JSON" do
      transcript = Fm::Transcript.new("not json{")
      transcript.entries.should be_empty
      transcript.size.should eq 0
      transcript.empty?.should be_true
      transcript.each { |_| raise "should not yield" }
    end

    # Regression: a non-array "entries" field returns [] instead of
    # raising a TypeCastError.
    it "returns empty entries when entries field is not an array" do
      transcript = Fm::Transcript.new(%({"transcript":{"entries":"oops"}}))
      transcript.entries.should be_empty
    end

    # Regression: a non-hash "transcript" field returns [] instead of
    # raising.
    it "returns empty entries when transcript field is not an object" do
      transcript = Fm::Transcript.new(%({"transcript":"oops"}))
      transcript.entries.should be_empty
    end

    # Regression: a top-level JSON primitive returns [] instead of raising.
    it "returns empty entries for a top-level JSON primitive" do
      transcript = Fm::Transcript.new(%("just a string"))
      transcript.entries.should be_empty
    end
  end

  describe "Response" do
    it "reports empty?" do
      Fm::Response.new("").empty?.should be_true
      Fm::Response.new("hello").empty?.should be_false
    end
  end

  # Regression: `timeout.total_milliseconds.to_u64` truncated any
  # sub-millisecond span to 0, which `Session#respond(timeout:)` treats as
  # "no timeout" — so a deliberately tiny timeout silently became an
  # unbounded wait — and raised a bare `OverflowError` for negative spans.
  describe "Fm.timeout_to_ms" do
    it "rounds a sub-millisecond timeout up instead of down to zero" do
      Fm.timeout_to_ms(0.5.milliseconds).should eq 1_u64
      Fm.timeout_to_ms(1.microsecond).should eq 1_u64
      Fm.timeout_to_ms(1.nanosecond).should eq 1_u64
    end

    it "reserves zero for an explicitly zero timeout" do
      Fm.timeout_to_ms(Time::Span.zero).should eq 0_u64
    end

    it "converts whole millisecond spans exactly" do
      Fm.timeout_to_ms(1.millisecond).should eq 1_u64
      Fm.timeout_to_ms(10.seconds).should eq 10_000_u64
      Fm.timeout_to_ms(2.minutes).should eq 120_000_u64
    end

    it "rounds a fractional millisecond span up" do
      Fm.timeout_to_ms(1500.microseconds).should eq 2_u64
    end

    it "raises ArgumentError for a negative timeout" do
      expect_raises(ArgumentError, "timeout must not be negative") do
        Fm.timeout_to_ms(-1.seconds)
      end
    end

    it "keeps a final nanosecond beyond floating point precision" do
      whole = Time::Span.new(seconds: 100_000_000)
      Fm.timeout_to_ms(whole + 1.nanosecond).should eq 100_000_000_001_u64
    end

    it "rounds exactly up to the saturation boundary" do
      seconds = (UInt64::MAX // 1000).to_i64
      span = Time::Span.new(seconds: seconds, nanoseconds: 614_000_000)
      Fm.timeout_to_ms(span).should eq UInt64::MAX - 1
      Fm.timeout_to_ms(span + 1.nanosecond).should eq UInt64::MAX
      Fm.timeout_to_ms(span + 2.milliseconds).should eq UInt64::MAX
    end

    it "saturates instead of overflowing for an absurdly large timeout" do
      Fm.timeout_to_ms(Time::Span::MAX).should eq UInt64::MAX
    end
  end

  describe "Fm.keep_alive" do
    it "compiles when called with several types" do
      # Instantiating it for two types used to crash the compiler
      # (`BUG: trying to downcast`), which broke any program that called
      # `respond` and `from_transcript(..., tools:)`.
      Fm.keep_alive(TestTool.new)
      Fm.keep_alive("transcript")
    end
  end

  describe "StreamState" do
    it "starts without error" do
      chunks = [] of String
      state = Fm::Session::StreamState.new(->(s : String) { chunks << s })
      state.error.should be_nil
      state.error_code.should eq 0
    end

    it "records error" do
      state = Fm::Session::StreamState.new(->(_s : String) { })
      state.error = "something failed"
      state.error_code = 6
      state.error.should eq "something failed"
      state.error_code.should eq 6
    end

    it "raises a recorded error with structured details" do
      state = Fm::Session::StreamState.new(->(_s : String) { })
      state.error = "too long"
      state.error_code = Fm::GenerationErrorCode::ExceededContextWindowSize.value
      state.error_details_json = %({"version":1,"contextSize":8192,"tokenCount":9000})

      error = expect_raises(Fm::ExceededContextWindowSizeError) do
        state.raise_if_error!
      end
      error.context_size.should eq 8192
      error.token_count.should eq 9000
    end

    it "raises recorded error" do
      state = Fm::Session::StreamState.new(->(_s : String) { })
      state.error = "timed out"
      state.error_code = Fm::GenerationErrorCode::Timeout.value
      expect_raises(Fm::TimeoutError) do
        state.raise_if_error!
      end
    end

    it "does not raise when no error" do
      state = Fm::Session::StreamState.new(->(_s : String) { })
      state.raise_if_error! # should not raise
    end

    # Regression: an exception raised by the caller's block used to unwind
    # straight into the Swift frame that invoked the callback. That frame runs
    # in a `DispatchQueue.sync` on a detached task and owns the semaphore the
    # FFI call is blocked on, so the process aborted instead of the caller
    # seeing an ordinary Crystal exception.
    it "captures an exception raised by the caller's block" do
      state = Fm::Session::StreamState.new(->(_s : String) { raise "block blew up" })
      state.deliver("chunk")
      state.callback_error.should_not be_nil
      state.callback_error.not_nil!.message.should eq "block blew up"
    end

    it "re-raises the caller's exception with its original type" do
      state = Fm::Session::StreamState.new(->(_s : String) { raise KeyError.new("missing") })
      state.deliver("chunk")
      expect_raises(KeyError, "missing") do
        state.raise_if_error!
      end
    end

    it "stops delivering chunks once the block has raised" do
      seen = [] of String
      state = Fm::Session::StreamState.new(->(s : String) {
        seen << s
        raise "stop" if s == "b"
      })
      state.deliver("a")
      state.deliver("b")
      state.deliver("c")
      seen.should eq ["a", "b"]
    end

    it "prefers the block's exception over the cancellation it triggered" do
      state = Fm::Session::StreamState.new(->(_s : String) { raise "from block" })
      state.deliver("chunk")
      state.error = "Cancelled"
      state.error_code = Fm::GenerationErrorCode::Cancelled.value
      ex = expect_raises(Exception) { state.raise_if_error! }
      ex.message.should eq "from block"
      ex.should_not be_a(Fm::CancelledError)
    end

    it "invokes the cancel hook once when the block raises" do
      cancels = 0
      state = Fm::Session::StreamState.new(
        ->(_s : String) { raise "boom" },
        -> { cancels += 1; nil }
      )
      state.deliver("a")
      state.deliver("b")
      cancels.should eq 1
    end

    it "does not cancel when the block succeeds" do
      cancels = 0
      state = Fm::Session::StreamState.new(->(_s : String) { }, -> { cancels += 1; nil })
      state.deliver("a")
      cancels.should eq 0
    end

    it "still reports the block's exception when cancelling fails" do
      state = Fm::Session::StreamState.new(
        ->(_s : String) { raise "original" },
        -> { raise "cancel failed" }
      )
      state.deliver("a")
      state.callback_error.not_nil!.message.should eq "original"
      expect_raises(Exception, "original") { state.raise_if_error! }
    end

    it "delivers normally when the block does not raise" do
      seen = [] of String
      state = Fm::Session::StreamState.new(->(s : String) { seen << s })
      state.deliver("a")
      state.deliver("b")
      seen.should eq ["a", "b"]
      state.callback_error.should be_nil
      state.raise_if_error!
    end

    it "invokes on_chunk callback" do
      chunks = [] of String
      state = Fm::Session::StreamState.new(->(s : String) { chunks << s })
      state.on_chunk.call("hello")
      state.on_chunk.call(" world")
      chunks.should eq ["hello", " world"]
    end
  end

  # Regression: `Fm::Generable` used to emit plain JSON Schema, which
  # `FoundationModels.GenerationSchema` cannot decode. Every structured request
  # therefore fell through to the prompt-based fallback in `ext/ffi.swift`, and
  # every tool collapsed into the generic `invoke_tool` bridge. The shapes
  # asserted below were checked against the real decoder on the macOS 26.5 SDK.
  describe Fm::Schema do
    it "gives a Generable schema the keys the native decoder requires" do
      schema = TestPerson.json_schema
      schema["type"].as_s.should eq "object"
      schema["title"].as_s.should eq "TestPerson"
      schema["additionalProperties"].as_bool.should be_false
      schema["x-order"].as_a.map(&.as_s).should eq ["name", "age", "active"]
      schema["required"].as_a.map(&.as_s).should eq ["name", "age", "active"]
    end

    it "always emits required, even when every field is optional" do
      TestWithNilableUnion.json_schema["required"].as_a.should be_empty
    end

    it "lists optional fields in x-order but not in required" do
      schema = TestWithOptional.json_schema
      schema["x-order"].as_a.map(&.as_s).should eq ["name", "nickname", "score", "tags"]
      schema["required"].as_a.map(&.as_s).should eq ["name", "score", "tags"]
    end

    it "orders x-order by the renamed JSON key" do
      TestWithJsonField.json_schema["x-order"].as_a.map(&.as_s).should eq ["full_name"]
    end

    it "keeps a nested Generable's own type name as its title" do
      nested = TestNested.json_schema["properties"]["person"]
      nested["title"].as_s.should eq "TestPerson"
      nested["additionalProperties"].as_bool.should be_false
      nested["x-order"].as_a.map(&.as_s).should eq ["name", "age", "active"]
    end

    it "titles an anonymous union node" do
      TestWithUnion.json_schema["properties"]["value"]["title"].as_s.should eq "TestWithUnionValue"
    end

    it "leaves a Hash schema as a map rather than a property bag" do
      metadata = TestWithHash.json_schema["properties"]["metadata"]
      metadata["additionalProperties"]["type"].as_s.should eq "string"
      metadata["x-order"]?.should be_nil
      metadata["title"]?.should be_nil
    end

    it "leaves an enum node untouched" do
      color = TestWithEnum.json_schema["properties"]["color"]
      color["type"].as_s.should eq "string"
      color["enum"].as_a.map(&.as_s).should eq ["red", "green", "blue"]
      color["title"]?.should be_nil
    end

    it "carries a non-string Guide constant as a single-value enum" do
      # `const` only accepts a string; a numeric one used to make the whole
      # document undecodable.
      schema = TestWithNumericConstant.json_schema
      answer = schema["properties"]["answer"]
      answer["const"]?.should be_nil
      answer["enum"].as_a.map(&.as_i).should eq [42]
    end

    it "keeps a string Guide constant as const" do
      TestWithGuide.json_schema["properties"]["kind"]["const"].as_s.should eq "movie"
    end

    it "normalizes a hand-written object schema" do
      raw = %({"type":"object","properties":{"city":{"type":"string"},"population":{"type":"integer"}},"required":["city","population"]})
      schema = JSON.parse(Fm::Schema.normalize_json(raw))
      schema["title"].as_s.should eq "Root"
      schema["additionalProperties"].as_bool.should be_false
      schema["x-order"].as_a.map(&.as_s).should eq ["city", "population"]
      schema["required"].as_a.map(&.as_s).should eq ["city", "population"]
    end

    it "normalizes nested objects reached through properties, items and anyOf" do
      raw = %({"type":"object","properties":{"people":{"type":"array","items":{"type":"object","properties":{"name":{"type":"string"}},"required":["name"]}}}})
      item = JSON.parse(Fm::Schema.normalize_json(raw))["properties"]["people"]["items"]
      item["title"].as_s.should eq "RootPeopleItem"
      item["additionalProperties"].as_bool.should be_false
      item["x-order"].as_a.map(&.as_s).should eq ["name"]
    end

    it "rewrites oneOf as anyOf" do
      raw = %({"type":"object","properties":{"v":{"oneOf":[{"type":"string"},{"type":"integer"}]}},"required":["v"]})
      value = JSON.parse(Fm::Schema.normalize_json(raw))["properties"]["v"]
      value["oneOf"]?.should be_nil
      value["anyOf"].as_a.size.should eq 2
      value["title"].as_s.should eq "RootV"
    end

    it "uses the supplied root title" do
      raw = %({"type":"object","properties":{"a":{"type":"string"}},"required":["a"]})
      JSON.parse(Fm::Schema.normalize_json(raw, "Weather"))["title"].as_s.should eq "Weather"
    end

    it "keeps an x-order the caller already supplied" do
      raw = %({"title":"P","type":"object","additionalProperties":false,"x-order":["b","a"],"required":[],"properties":{"a":{"type":"string"},"b":{"type":"string"}}})
      JSON.parse(Fm::Schema.normalize_json(raw))["x-order"].as_a.map(&.as_s).should eq ["b", "a"]
    end

    it "is idempotent" do
      raw = %({"type":"object","properties":{"v":{"oneOf":[{"type":"string"},{"type":"integer"}]}}})
      once = Fm::Schema.normalize_json(raw)
      Fm::Schema.normalize_json(once).should eq once
    end

    it "returns malformed JSON unchanged instead of raising" do
      Fm::Schema.normalize_json("not json").should eq "not json"
    end

    it "returns a non-object schema unchanged" do
      Fm::Schema.normalize_json("[1,2,3]").should eq "[1,2,3]"
    end

    it "spells an argument-less tool schema as an explicit empty object" do
      empty = {"type" => "object", "title" => "noArgs", "properties" => {} of String => String,
               "additionalProperties" => false, "required" => [] of String, "x-order" => [] of String}
      [%({}), %({"type":"object"}), %({"description":"none"}), %({"type":"object","required":[]})].each do |raw|
        schema = Fm::Schema.normalize_arguments(JSON.parse(raw), "noArgs")
        empty.each { |key, value| schema[key].to_json.should eq(value.to_json) }
      end
    end

    it "leaves an arguments schema that may carry fields alone" do
      [
        %({"type":"object","additionalProperties":{"type":"string"}}),
        %({"type":"object","additionalProperties":true}),
        %({"type":"object","patternProperties":{"^x":{"type":"string"}}}),
        %({"allOf":[{"properties":{"a":{"type":"string"}}}]}),
        %({"type":"object","required":["city"]}),
        %({"type":"string"}),
      ].each do |raw|
        Fm::Schema.normalize_arguments(JSON.parse(raw), "t")["properties"]?.should be_nil
      end
    end

    it "embeds normalized schemas as objects in each tool definition" do
      tool = TestTool.new
      schema = Fm::Schema.normalize_arguments(tool.arguments_schema, tool.name)
      expected = {"name" => tool.name, "description" => tool.description, "argumentsSchema" => schema}
      Fm::Tool.tools_to_json([tool, tool] of Fm::Tool).should eq([expected, expected].to_json)
    end

    it "normalizes a tool's arguments schema so Swift can register it natively" do
      json = JSON.parse(Fm::Tool.tools_to_json([TestTool.new] of Fm::Tool))
      schema = json[0]["argumentsSchema"]
      schema["title"].as_s.should eq "testTool"
      schema["additionalProperties"].as_bool.should be_false
      schema["x-order"].as_a.map(&.as_s).should eq ["input"]
      schema["required"].as_a.map(&.as_s).should eq ["input"]
    end
  end
end

describe "token estimation with a large character budget" do
  it "rounds up without overflowing" do
    Fm.estimate_tokens("ab", Int32::MAX).should eq(1)
    Fm.estimate_tokens("", Int32::MAX).should eq(0)
  end
end

describe "context budget arithmetic" do
  it "clamps the computed budget to the range of the public result" do
    high = Fm::ContextLimit.new(max_tokens: Int32::MAX, reserved_response_tokens: -1)
    low = Fm::ContextLimit.new(max_tokens: Int32::MIN, reserved_response_tokens: 1)
    Fm.context_usage_from_transcript("text", high).available_tokens.should eq(Int32::MAX)
    Fm.context_usage_from_transcript("text", low).available_tokens.should eq(0)
  end
end

describe "Fm.each_transcript_chunk" do
  it "trims a fitting chunk but counts the last implicit newline" do
    chunks = [] of String
    Fm.each_transcript_chunk(" a\nb\n", 5, 1) { |chunk| chunks << chunk }
    Fm.each_transcript_chunk(" a\nb", 4, 1) { |chunk| chunks << chunk }
    Fm.each_transcript_chunk(" a\r\nb ", 10, 1) { |chunk| chunks << chunk }
    chunks.should eq(["a\nb", " a", "b", "a\nb"])
  end
end

describe "Fm.context_usage_from_transcript" do
  it "counts rendered characters including roles, empty lines and fallback input" do
    inputs = [%([{"role":"사용자","text":"😃","content":"한"},{"prompt":{"response":""}}]), %({"text":""}), "[]", "{broken"]
    inputs.each do |json|
      {0, 1, 4}.each do |ratio|
        limit = Fm::ContextLimit.new(chars_per_token: ratio)
        expected = Fm.estimate_tokens(Fm.transcript_to_text(json), ratio)
        Fm.context_usage_from_transcript(json, limit).estimated_tokens.should eq(expected)
      end
    end
  end
end

describe "Private model diagnostics" do
  it "keeps transcript content out of inspection even after parsing" do
    json = %({"transcript":{"entries":[{"text":"private-text"}]}})
    transcript = Fm::Transcript.new(json)
    transcript.inspect.should_not contain("private-text")
    transcript.size.should eq(1)
    [transcript].inspect.should_not contain("private-text")
    transcript.to_json.should eq(json)
  end

  it "omits response content and usage metadata without changing explicit text output" do
    usage = Fm::Usage.new(1, 0, 2, 0, metadata: JSON::Any.new("private-metadata"))
    response = Fm::Response.new("private-text", usage)
    response.inspect.should_not contain("private-")
    [response].inspect.should_not contain("private-")
    response.to_s.should eq("private-text")
  end
end

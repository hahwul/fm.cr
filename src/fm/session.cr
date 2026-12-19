require "json"

module Fm
  # A session that interacts with the language model.
  #
  # A session maintains conversation context between requests, enabling
  # multi-turn conversations. Create a new session for each conversation
  # or reuse for multi-turn dialogue.
  #
  # ```
  # model = Fm::SystemLanguageModel.new
  # session = Fm::Session.new(model)
  # response = session.respond("Hello!")
  # puts response.content
  # ```
  #
  # Prompts and instructions cross into the native layer as C strings, so one
  # containing a null byte raises `ArgumentError` instead of being cut short.
  class Session
    # Creates a new session with optional instructions, tools, and/or adapters.
    #
    # ```
    # session = Fm::Session.new(model)
    # session = Fm::Session.new(model, instructions: "Be helpful.")
    # session = Fm::Session.new(model, tools: [my_tool])
    # session = Fm::Session.new(model, adapters: [my_adapter])
    # session = Fm::Session.new(model, instructions: "Be helpful.", tools: [my_tool], adapters: [my_adapter])
    # ```
    def initialize(model : SystemLanguageModel, *, instructions : String? = nil, tools : Array(Tool)? = nil, adapters : Array(Adapter)? = nil)
      instructions_ptr = instructions ? instructions.check_no_null_byte("instructions").to_unsafe : Pointer(LibC::Char).null
      tools_json, user_data, @tool_box = Session.prepare_tools(tools)
      tools_json_ptr = tools_json ? tools_json.to_unsafe : Pointer(LibC::Char).null
      adapter_ptrs, adapter_count = Session.prepare_adapters(adapters)
      @adapter_ptrs = adapter_ptrs
      @adapters = adapters

      error = Fm.make_error_ptr

      @ptr = LibFmFfi.fm_session_create(
        model.to_unsafe,
        instructions_ptr,
        adapter_ptrs,
        adapter_count,
        tools_json_ptr,
        user_data,
        ->Session.tool_callback(Void*, LibC::Char*, LibC::Char*),
        error
      )

      Fm.check_error!(error.value)

      if @ptr.null?
        raise InternalError.new(
          "Session creation returned null without error. " \
          "Check model availability and instructions validity."
        )
      end
    end

    # :nodoc:
    protected def initialize(@ptr : Void*, @tool_box : Void*?, @adapters : Array(Adapter)? = nil, @adapter_ptrs : Pointer(Void*) = Pointer(Void*).null)
    end

    # Creates a session from a `Transcript` object.
    #
    # Optionally restores instructions, tools, and adapters so the
    # resumed session behaves identically to the original.
    #
    # ```
    # transcript = session.transcript
    # restored = Fm::Session.from_transcript(model, transcript,
    #   instructions: "Be helpful.",
    #   tools: [my_tool],
    #   adapters: [my_adapter],
    # )
    # ```
    def self.from_transcript(
      model : SystemLanguageModel,
      transcript : Transcript,
      *,
      instructions : String? = nil,
      tools : Array(Tool)? = nil,
      adapters : Array(Adapter)? = nil,
    ) : self
      from_transcript(model, transcript.json,
        instructions: instructions,
        tools: tools,
        adapters: adapters,
      )
    end

    # Creates a session from a transcript JSON string.
    #
    # Optionally restores instructions, tools, and adapters so the
    # resumed session behaves identically to the original. `instructions`
    # apply only when the transcript does not already contain an
    # instructions entry; one that does keeps its own.
    #
    # ```
    # json = session.transcript_json
    # restored = Fm::Session.from_transcript(model, json,
    #   instructions: "Be helpful.",
    #   tools: [my_tool],
    #   adapters: [my_adapter],
    # )
    # ```
    def self.from_transcript(
      model : SystemLanguageModel,
      transcript_json : String,
      *,
      instructions : String? = nil,
      tools : Array(Tool)? = nil,
      adapters : Array(Adapter)? = nil,
    ) : self
      instructions_ptr = instructions ? instructions.check_no_null_byte("instructions").to_unsafe : Pointer(LibC::Char).null
      tools_json, user_data, tool_box = prepare_tools(tools)
      tools_json_ptr = tools_json ? tools_json.to_unsafe : Pointer(LibC::Char).null
      adapter_ptrs, adapter_count = prepare_adapters(adapters)

      error = Fm.make_error_ptr

      # Safety contract: `fm_session_from_transcript` is a *synchronous* FFI
      # call. Swift parses/copies the `tools_json` C string before returning,
      # so the buffer only needs to stay alive for the duration of this call.
      # `tools_json` is a local with no use after the call, so `Fm.keep_alive`
      # below keeps the String — and thus the C buffer behind
      # `tools_json_ptr` — reachable across the call, guarding against a
      # use-after-free should Swift ever briefly retain it.
      ptr = LibFmFfi.fm_session_from_transcript(
        model.to_unsafe,
        transcript_json.to_unsafe,
        instructions_ptr,
        adapter_ptrs,
        adapter_count,
        tools_json_ptr,
        user_data,
        ->Session.tool_callback(Void*, LibC::Char*, LibC::Char*),
        error
      )

      # Keep `tools_json` reachable until the FFI call has fully returned (see
      # the safety contract above).
      tools_json.try { |json| Fm.keep_alive(json) }

      Fm.check_error!(error.value)

      if ptr.null?
        raise InternalError.new(
          "Session creation from transcript returned null without error."
        )
      end

      new(ptr, tool_box, adapters, adapter_ptrs)
    end

    # :nodoc:
    def to_unsafe : Void*
      @ptr
    end

    # Sends a prompt and waits for the complete response.
    #
    # ```
    # response = session.respond("What is the capital of France?")
    # puts response.content
    # ```
    def respond(
      prompt : String,
      options : GenerationOptions = GenerationOptions.default,
      *,
      context_options : ContextOptions = ContextOptions.default,
    ) : Response
      error = Fm.make_error_ptr
      request_options = Session.request_options_json(options, context_options)

      response_ptr = LibFmFfi.fm_session_respond(
        @ptr,
        prompt.check_no_null_byte("prompt").to_unsafe,
        request_options.to_unsafe,
        error
      )
      Fm.keep_alive(self) # the session must outlive the wait; see `Fm.keep_alive`

      Response.new(Session.extract_ffi_string!(response_ptr, error), last_usage)
    end

    # Sends a prompt and waits for the response, with a timeout.
    #
    # A zero timeout means "no timeout" and delegates to `#respond`. Any other
    # positive `timeout` is honoured, rounded up to the 1 ms resolution of the
    # underlying FFI call. A negative `timeout` raises `ArgumentError`.
    # Tools run on the calling thread, so a timeout that expires while one is
    # running is reported once that tool returns.
    def respond(
      prompt : String,
      options : GenerationOptions = GenerationOptions.default,
      *,
      timeout : Time::Span,
      context_options : ContextOptions = ContextOptions.default,
    ) : Response
      timeout_ms = Fm.timeout_to_ms(timeout)

      if timeout_ms == 0
        return respond(prompt, options, context_options: context_options)
      end

      error = Fm.make_error_ptr
      request_options = Session.request_options_json(options, context_options)

      response_ptr = LibFmFfi.fm_session_respond_with_timeout(
        @ptr,
        prompt.check_no_null_byte("prompt").to_unsafe,
        request_options.to_unsafe,
        timeout_ms,
        error
      )
      Fm.keep_alive(self) # the session must outlive the wait; see `Fm.keep_alive`

      Response.new(Session.extract_ffi_string!(response_ptr, error), last_usage)
    end

    # Sends a prompt and streams the response via a block.
    #
    # The block receives each text chunk as it arrives from the model.
    # This method blocks until streaming is complete.
    #
    # ```
    # session.stream("Tell me a story") do |chunk|
    #   print chunk
    # end
    # ```
    def stream(
      prompt : String,
      options : GenerationOptions = GenerationOptions.default,
      *,
      context_options : ContextOptions = ContextOptions.default,
      &block : String ->
    ) : Nil
      state = StreamState.new(block, -> { cancel })
      boxed = Box(StreamState).box(state)
      request_options = Session.request_options_json(options, context_options)

      LibFmFfi.fm_session_stream(
        @ptr,
        prompt.check_no_null_byte("prompt").to_unsafe,
        request_options.to_unsafe,
        boxed,
        ->Session.on_chunk(Void*, LibC::Char*),
        ->Session.on_done(Void*),
        ->Session.on_error(Void*, Int32, LibC::Char*, LibC::Char*)
      )
      Fm.keep_alive(self) # the session must outlive the wait; see `Fm.keep_alive`

      state.raise_if_error!
    end

    # Cancels the ongoing request (`#respond`, `#stream`, ...), which then
    # raises `CancelledError`. Call it from another fiber (other fibers keep
    # running while a request waits for the model) or from a stream block.
    def cancel : Nil
      LibFmFfi.fm_session_cancel(@ptr)
    end

    # Checks if the session is currently generating a response.
    def responding? : Bool
      LibFmFfi.fm_session_is_responding(@ptr)
    end

    # Returns token usage accumulated by this session (macOS 27+).
    def usage : Usage?
      Session.extract_usage(LibFmFfi.fm_session_get_usage(@ptr))
    end

    # Returns token usage for the most recently completed response, including
    # a streamed or structured response (macOS 27+).
    def last_usage : Usage?
      Session.extract_usage(LibFmFfi.fm_session_get_last_usage(@ptr))
    end

    # Returns the session transcript as a `Transcript` object.
    #
    # ```
    # transcript = session.transcript
    # puts transcript.entries.size
    # File.write("session.json", transcript.to_json)
    # ```
    def transcript : Transcript
      Transcript.new(transcript_json)
    end

    # Gets the session transcript as a raw JSON string.
    def transcript_json : String
      error = Fm.make_error_ptr
      ptr = LibFmFfi.fm_session_get_transcript(@ptr, error)
      Fm.check_error!(error.value)
      if ptr.null?
        raise InternalError.new("Transcript retrieval returned null without error")
      end
      String.new(ptr)
    ensure
      LibFmFfi.fm_string_free(ptr) if ptr && !ptr.null?
    end

    # Prewarms the model with an optional prompt prefix.
    def prewarm(prompt_prefix : String? = nil) : Nil
      prefix_ptr = prompt_prefix ? prompt_prefix.check_no_null_byte("prompt_prefix").to_unsafe : Pointer(LibC::Char).null
      LibFmFfi.fm_session_prewarm(@ptr, prefix_ptr)
    end

    # Sends a prompt and returns a structured JSON response matching a schema.
    #
    # ```
    # schema = %({"type":"object","properties":{"name":{"type":"string"}},"required":["name"]})
    # json = session.respond_json("Generate a person", schema)
    # ```
    def respond_json(
      prompt : String,
      schema_json : String,
      options : GenerationOptions = GenerationOptions.default,
      *,
      context_options : ContextOptions = ContextOptions.default,
    ) : String
      # Hand-written schemas go through the same normalization as `Generable`
      # ones: without it the native guided-generation path rejects the document
      # and Swift quietly falls back to asking for JSON in the prompt.
      schema = Schema.normalize_json(schema_json)

      error = Fm.make_error_ptr
      request_options = Session.request_options_json(options, context_options)

      response_ptr = LibFmFfi.fm_session_respond_json(
        @ptr,
        prompt.check_no_null_byte("prompt").to_unsafe,
        schema.to_unsafe,
        request_options.to_unsafe,
        error
      )
      Fm.keep_alive(self) # the session must outlive the wait; see `Fm.keep_alive`

      Session.extract_ffi_string!(response_ptr, error, "Received null response from JSON generation")
    end

    # Sends a prompt and returns a deserialized structured response.
    #
    # The type `T` must include `JSON::Serializable` and `Fm::Generable`.
    #
    # ```
    # struct Person
    #   include JSON::Serializable
    #   include Fm::Generable
    #
    #   getter name : String
    #   getter age : Int32
    # end
    #
    # person = session.respond_structured(Person, "Generate a fictional person")
    # puts person.name
    # ```
    def respond_structured(
      type : T.class,
      prompt : String,
      options : GenerationOptions = GenerationOptions.default,
      *,
      context_options : ContextOptions = ContextOptions.default,
    ) : T forall T
      schema = T.json_schema.to_json
      json_str = respond_json(prompt, schema, options, context_options: context_options)
      T.from_json(json_str)
    end

    # Streams a structured JSON response matching a schema.
    def stream_json(
      prompt : String,
      schema_json : String,
      options : GenerationOptions = GenerationOptions.default,
      *,
      context_options : ContextOptions = ContextOptions.default,
      &block : String ->
    ) : Nil
      schema = Schema.normalize_json(schema_json)
      state = StreamState.new(block, -> { cancel })
      boxed = Box(StreamState).box(state)
      request_options = Session.request_options_json(options, context_options)

      LibFmFfi.fm_session_stream_json(
        @ptr,
        prompt.check_no_null_byte("prompt").to_unsafe,
        schema.to_unsafe,
        request_options.to_unsafe,
        boxed,
        ->Session.on_chunk(Void*, LibC::Char*),
        ->Session.on_done(Void*),
        ->Session.on_error(Void*, Int32, LibC::Char*, LibC::Char*)
      )
      Fm.keep_alive(self) # the session must outlive the wait; see `Fm.keep_alive`

      state.raise_if_error!
    end

    def finalize
      unless @ptr.null?
        LibFmFfi.fm_session_free(@ptr)
        @ptr = Pointer(Void).null
      end
      @adapter_ptrs = Pointer(Void*).null
    end

    # -- Helper methods --

    # :nodoc:
    # Extracts a String from an FFI char pointer, checking for errors and freeing memory.
    protected def self.extract_ffi_string!(ptr : LibC::Char*, error : Pointer(Void*), null_message : String = "Received null response") : String
      Fm.check_error!(error.value)

      if ptr.null?
        raise GenerationError.new(null_message)
      end

      String.new(ptr)
    ensure
      LibFmFfi.fm_string_free(ptr) unless ptr.null?
    end

    # :nodoc:
    # Usage is advisory: a payload this side cannot parse must not turn a
    # successful generation into an exception.
    protected def self.extract_usage(ptr : LibC::Char*) : Usage?
      return if ptr.null?

      json = begin
        String.new(ptr)
      ensure
        LibFmFfi.fm_string_free(ptr)
      end

      begin
        Usage.from_json(json)
      rescue JSON::ParseException
        nil
      end
    end

    # :nodoc:
    # FoundationModels keeps generation and context options as separate Swift
    # values. They share one JSON payload at the C boundary so the existing ABI
    # remains compatible with clients that call the exported symbols directly.
    # Without context options the payload is byte-identical to the pre-macOS 27
    # one, so the native side keeps taking the legacy code path.
    def self.request_options_json(options : GenerationOptions, context_options : ContextOptions) : String
      return options.to_json if context_options.empty?

      fields = JSON.parse(options.to_json).as_h
      fields["contextOptions"] = JSON.parse(context_options.to_json)
      JSON::Any.new(fields).to_json
    end

    # :nodoc:
    # Prepares tool JSON and boxing for FFI calls.
    # Returns the JSON String (to keep it alive for GC safety), user_data pointer, and tool_box.
    protected def self.prepare_tools(tools : Array(Tool)?) : {String?, Void*, Void*?}
      if tools && !tools.empty?
        tools_json = Tool.tools_to_json(tools)
        boxed = Box(Array(Tool)).box(tools)
        {tools_json, boxed, boxed}
      else
        {nil, Pointer(Void).null, nil}
      end
    end

    # :nodoc:
    # Prepares adapter pointers for FFI calls.
    protected def self.prepare_adapters(adapters : Array(Adapter)?) : {Pointer(Void*), Int32}
      if adapters && !adapters.empty?
        count = adapters.size.to_i32
        ptrs = Pointer(Void*).malloc(count)
        adapters.each_with_index do |adapter, i|
          ptrs[i] = adapter.to_unsafe
        end
        {ptrs, count}
      else
        {Pointer(Void*).null, 0_i32}
      end
    end

    # -- Streaming callback infrastructure --

    # :nodoc:
    class StreamState
      property error : String?
      property error_code : Int32 = 0
      property error_details_json : String?
      getter on_chunk : String ->

      # An exception raised by the caller's block. Stored as the original
      # object so its class and backtrace survive being carried across the
      # FFI boundary.
      getter callback_error : Exception?

      # `on_cancel` stops the in-flight stream after the caller's block raises.
      #
      # It is injected rather than calling `LibFmFfi.fm_session_cancel` here on
      # purpose. Crystal only emits a `lib`'s link flags when one of its funs is
      # reachable in the compiled program, and the spec suite is pure Crystal —
      # it never reaches the FFI, so it links without `ext/libfm_ffi.a` being
      # built. Naming an `fm_*` fun from a method the specs *do* exercise
      # (`#deliver`) would drag the archive into every `crystal spec` link.
      def initialize(@on_chunk : String ->, @on_cancel : Proc(Nil)? = nil)
        @error = nil
      end

      # Hands a chunk to the caller's block, keeping any exception it raises on
      # this side of the FFI boundary.
      #
      # A Crystal exception must never unwind through the Swift frame that
      # invoked this callback: that frame is the native callback pump inside
      # `fm_session_stream`, with a detached task blocked on its result, so
      # unwinding past it aborts the process (and would otherwise leave the
      # task waiting forever). Record the exception instead, stop
      # delivering, and ask the session to cancel so the FFI call returns
      # promptly; `#raise_if_error!` re-raises it to the caller afterwards.
      def deliver(chunk : String) : Nil
        return if @callback_error
        begin
          @on_chunk.call(chunk)
        rescue ex
          @callback_error = ex
          begin
            @on_cancel.try &.call
          rescue
            # Cancellation is best effort; the caller's exception is what
            # matters and must not be masked by a failure to cancel.
          end
        end
      end

      # Raises the appropriate error if one was recorded during streaming.
      #
      # An exception from the caller's own block takes precedence over the
      # cancellation it triggered.
      def raise_if_error! : Nil
        if ex = @callback_error
          raise ex
        end

        if err = @error
          raise Fm.error_from_stream(@error_code, err, @error_details_json)
        end
      end
    end

    # :nodoc:
    protected def self.on_chunk(user_data : Void*, chunk : LibC::Char*) : Nil
      return if user_data.null? || chunk.null?
      state = Box(StreamState).unbox(user_data)
      state.deliver(String.new(chunk))
    rescue
      # Unreachable in practice (`deliver` handles block failures), but an
      # exception escaping into the Swift caller aborts the process, so this
      # callback must not raise under any circumstance.
      nil
    end

    # :nodoc:
    protected def self.on_done(user_data : Void*) : Nil
    end

    # :nodoc:
    protected def self.on_error(
      user_data : Void*,
      code : Int32,
      message : LibC::Char*,
      details_json : LibC::Char*,
    ) : Nil
      return if user_data.null?
      state = Box(StreamState).unbox(user_data)
      msg = message.null? ? "Streaming error (no message)" : String.new(message)
      state.error = msg
      state.error_code = code
      state.error_details_json = String.new(details_json) unless details_json.null?
    rescue
      # Must not raise into the Swift caller; see `on_chunk`.
      nil
    end

    # -- Tool callback --

    # A pre-serialized `ToolResult` for failures that happen while building the
    # normal error payload. Used as the last resort in `tool_callback`, which
    # must not raise and must not risk raising a second time.
    private TOOL_DISPATCH_FAILED_JSON = %({"success":false,"error":"Tool dispatch failed"})

    # :nodoc:
    # Dispatches a model tool call to the matching `Tool`.
    #
    # Invoked by Swift, so it must return a result for every input and must
    # never let a Crystal exception unwind into its caller — doing so aborts
    # the process rather than raising. Everything, not just `Tool#call`, runs
    # inside the rescue: an overridden `Tool#name` or a `ToolResult`
    # serialization failure can raise just as easily.
    protected def self.tool_callback(user_data : Void*, tool_name : LibC::Char*, arguments_json : LibC::Char*) : LibC::Char*
      if user_data.null? || tool_name.null?
        result = ToolResult.error("Invalid callback parameters")
        return LibC.strdup(result.to_json)
      end

      tools = Box(Array(Tool)).unbox(user_data)
      name = String.new(tool_name)
      args_str = arguments_json.null? ? "{}" : String.new(arguments_json)

      tool = tools.find { |t| t.name == name }
      unless tool
        result = ToolResult.error("Unknown tool: #{name}")
        return LibC.strdup(result.to_json)
      end

      result = begin
        args = JSON.parse(args_str)
        output = tool.call(args)
        ToolResult.success(output)
      rescue ex
        ToolResult.error(ex.message || "Tool invocation failed")
      end

      LibC.strdup(result.to_json)
    rescue ex
      begin
        LibC.strdup(ToolResult.error("Tool dispatch failed: #{ex.message}").to_json)
      rescue
        LibC.strdup(TOOL_DISPATCH_FAILED_JSON)
      end
    end
  end
end

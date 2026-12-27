require "utcp"
require "../toolcall"

# Offers the tools of UTCP manuals, named `manual.tool`.
#
# ```
# ToolCall::UTCP.new(app, "utcp.json")
# ToolCall::UTCP.new(app, "weather", UTCP::HTTP.new("https://example.com/utcp"))
# ```
class ToolCall::UTCP < ToolCall::Extension
  # :nodoc:
  class ManualTool < ToolCall::Tool
    def initialize(tool : ::UTCP::Tool, @client : ::UTCP::Client, name : String? = nil)
      @tool = tool
      super(name || tool.name, description: tool.description, inputs: tool.inputs, outputs: tool.outputs, tags: tool.tags)
    end

    def call(arguments : Hash(String, JSON::Any)) : JSON::Any
      @client.call(@tool.name, arguments)
    end

    # Manuals written by the Python implementation need their schemas cleaned up first.
    def validate(arguments : Hash(String, JSON::Any)) : Array(JSON::Schema::Error)
      @tool.validate(JSON::Any.new(arguments))
    end
  end

  # :nodoc:
  class ManualSource < ToolCall::Source
    # Like `.load`, but `$NAME` in *via* is no variable.
    def self.load_literally(name : String, via, root : String | Path) : ManualSource
      # utcp has no escape, but does not look for variables in the values of others.
      dollar = ::UTCP::Variables.qualify(DOLLAR, name.gsub(/[^a-zA-Z0-9_]/, '_'))
      load(name, escape(JSON.parse(via.to_json)).as_h, {dollar => "$"}, root)
    end

    private DOLLAR = "DOLLAR"

    private def self.escape(value : JSON::Any) : JSON::Any
      case raw = value.raw
      when String then JSON::Any.new(raw.gsub("$", "${#{DOLLAR}}"))
      when Array  then JSON::Any.new(raw.map { |item| escape(item) })
      when Hash   then JSON::Any.new(raw.transform_values { |item| escape(item) })
      else             value
      end
    end

    # Returns a source with the one manual *via* points to.
    def self.load(name : String, via, variables : Hash(String, String), root : String | Path) : ManualSource
      client = ::UTCP::Client.new(::UTCP::Config.new(variables: variables), validate: false, root: root)
      begin
        client.register(via, name: name)
      rescue ex
        client.close
        raise ex
      end
      new(client)
    end

    def initialize(@client : ::UTCP::Client)
    end

    def tools : Array(Tool)
      @client.tools.map { |tool| ManualTool.new(tool, @client).as(Tool) }
    end

    def close : Nil
      @client.close
    end
  end

  # Loads the manuals of *config*, a `UTCP::Config` or the path of a `utcp.json`.
  #
  # Manuals that fail are logged and left out, unless all do.
  def initialize(ctx : Cordis::Context, config : ::UTCP::Config | String | Path, *, name : String = "config", root : String | Path = Dir.current)
    super(ctx, "utcp/#{name}") do |_|
      client = ::UTCP::Client.new(config, validate: false, root: root)
      failures = client.failures
      if client.tools.empty? && !failures.empty?
        client.close
        raise failures.first_value
      end
      ManualSource.new(client).as(Source)
    end
  end

  # Loads the one manual *via* points to, such as a `UTCP::HTTP`.
  #
  # *variables* are named as in a `utcp.json`, starting with the name of the manual.
  def initialize(ctx : Cordis::Context, name : String, via, *, variables : Hash(String, String) = {} of String => String,
                 root : String | Path = Dir.current)
    super(ctx, "utcp/#{name}") { |_| ManualSource.load(name, via, variables, root).as(Source) }
  end
end

require "./utcp"

# Offers Bash commands as one tool.
#
# `UTCP_ARG_name_UTCP_END` in a command stands for the argument *name*, always as a single
# value.
#
# ```
# ToolCall::CLI.new(app, "git_log", "git log --oneline -n UTCP_ARG_count_UTCP_END", inputs: LogArgs)
# ```
class ToolCall::CLI < ToolCall::Extension
  private MANUAL = "cli"

  private class CommandSource < ToolCall::Source
    def initialize(@name : String, @client : ::UTCP::Client)
    end

    def tools : Array(Tool)
      @client.tools.map { |tool| UTCP::ManualTool.new(tool, @client, @name).as(Tool) }
    end

    def close : Nil
      @client.close
    end
  end

  # Creates the tool *name*, which runs *commands* in order in one shell.
  #
  # *inputs* is a JSON Schema or a type to generate one from. Commands see a few harmless
  # variables of this process and those in *env*. They start in *directory*.
  def initialize(ctx : Cordis::Context, name : String, *commands : String, inputs = nil, description : String = "",
                 env : Hash(String, String)? = nil, directory : String | Path = Dir.current)
    # utcp would look for variables in the values, and has no escape.
    env = env.try &.transform_values(&.gsub("$", "${DOLLAR}"))
    variables = {"#{MANUAL}_DOLLAR" => "$"}
    tool = ::UTCP::Tool.new(name, inputs: inputs, description: description, via: ::UTCP::CLI.new(*commands, env_vars: env))
    super(ctx, "cli/#{name}") do |_|
      client = ::UTCP::Client.new(::UTCP::Config.new(variables: variables), validate: false, root: directory)
      client.register(::UTCP::Text.new(::UTCP::Manual.new([tool]).to_json, allowed_communication_protocols: ["cli"]), name: MANUAL)
      CommandSource.new(name, client).as(Source)
    end
  end
end

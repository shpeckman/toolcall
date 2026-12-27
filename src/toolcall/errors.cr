# Base class of every error this library and its extensions raise on purpose.
alias ToolCall::Error = Guarded::Error

# Raised when tools, credentials or an extension are set up in a way that cannot work.
alias ToolCall::ConfigurationError = Guarded::ConfigurationError

# Raised when a tool is registered under a name that is taken.
class ToolCall::DuplicateTool < ToolCall::ConfigurationError
end

# Raised when no tool has the requested name.
class ToolCall::ToolNotFound < ToolCall::Error
end

# Raised before a tool runs with arguments that do not fit it.
class ToolCall::InvalidArguments < ToolCall::Error
  # Returns the violations of the schema.
  getter errors : Array(JSON::Schema::Error)

  def initialize(tool : String, @errors : Array(JSON::Schema::Error))
    super("Invalid arguments for #{tool}: #{@errors.join("; ")}")
  end
end

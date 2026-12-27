# Something that can be called by name with a JSON object.
#
# Use `.define` for tools written in Crystal, or subclass it for tools that live elsewhere.
abstract class ToolCall::Tool
  ANY = JSON::Any.new({} of String => JSON::Any)

  getter name : String
  getter description : String

  # Returns the JSON Schema of the arguments.
  getter inputs : JSON::Any

  # Returns the JSON Schema of the result, if it is known.
  getter outputs : JSON::Any?
  getter tags : Array(String)

  @validator : JSON::Schema::Validator?

  def initialize(@name : String, *, @description : String = "", @inputs : JSON::Any = ANY, @outputs : JSON::Any? = nil,
                 @tags : Array(String) = [] of String)
  end

  # Runs the tool. Use `Tools#call`, which applies hooks and validation.
  abstract def call(arguments : Hash(String, JSON::Any)) : JSON::Any

  # Returns the ways *arguments* violate `#inputs`; empty when they fit.
  #
  # Raises `ConfigurationError` when `#inputs` is not a usable schema.
  def validate(arguments : Hash(String, JSON::Any)) : Array(JSON::Schema::Error)
    validator.validate(JSON::Any.new(arguments))
  rescue ex : JSON::Schema::InvalidSchemaError | JSON::Schema::LimitError
    raise ConfigurationError.new("Cannot validate arguments of #{@name}: #{ex.message}", ex)
  end

  private def validator : JSON::Schema::Validator
    @validator ||= begin
      JSON::Schema::Validator.new(@inputs)
    rescue JSON::Schema::InvalidSchemaError
      # Patterns are written for JavaScript and may not compile here. Other defects raise again.
      JSON::Schema::Validator.new(@inputs, check_patterns: false)
    end
  end
end

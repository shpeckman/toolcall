abstract class ToolCall::Tool
  # Returns a tool that runs the block with its arguments as *inputs*.
  #
  # The result is anything that serializes to JSON.
  #
  # ```
  # struct AddArgs
  #   include JSON::Serializable
  #   getter a : Int32
  #   getter b : Int32
  # end
  #
  # ToolCall::Tool.define("add", AddArgs, description: "Adds two numbers") { |args| args.a + args.b }
  # ```
  def self.define(name : String, inputs : T.class, *, description : String = "", tags : Array(String) = [] of String,
                  &block : T -> _) : Tool forall T
    function = Function(T).new(name, description, tags) do |arguments|
      result = block.call(arguments)
      result.is_a?(JSON::Any) ? result : JSON.parse(result.to_json)
    end
    # Lets callers collect tools of different kinds in one array.
    function.as(Tool)
  end
end

# :nodoc:
class ToolCall::Function(T) < ToolCall::Tool
  def initialize(name : String, description : String, tags : Array(String), &@block : T -> JSON::Any)
    super(name, description: description, tags: tags, inputs: JSON.parse(T.json_schema.to_json))
  end

  def call(arguments : Hash(String, JSON::Any)) : JSON::Any
    @block.call(T.from_json(arguments.to_json))
  end
end

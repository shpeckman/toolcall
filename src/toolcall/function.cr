abstract class ToolCall::Tool
  # Returns the JSON Schema of *type*, to use as `#inputs`.
  #
  # The type itself is at the root, and nested types that refer to themselves are under `$defs`.
  def self.schema(type : T.class) : JSON::Any forall T
    document = JSON::Schema.document(type)
    hash = document.as_h
    definitions = hash["$defs"]?.try(&.as_h) || return document
    reference = hash["$ref"]?.try(&.as_s) || return document
    name = reference.lchop("#/$defs/")
    root = definitions[name]?.try(&.as_h?) || return document

    # Types that contain themselves still need their definition.
    recursive = definitions.to_json.includes?({"$ref" => reference}.to_json[1..-2])
    definitions = definitions.reject(name) unless recursive
    root = root.merge({"$defs" => JSON::Any.new(definitions)}) unless definitions.empty?
    JSON::Any.new(root)
  end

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
    super(name, description: description, tags: tags, inputs: Tool.schema(T))
  end

  def call(arguments : Hash(String, JSON::Any)) : JSON::Any
    @block.call(read(arguments))
  end

  # The schema allows values that the type cannot hold, such as integers beyond `Int32`.
  private def read(arguments : Hash(String, JSON::Any)) : T
    T.from_json(arguments.to_json)
  rescue ex : JSON::ParseException
    message = ex.message.to_s.lines.first? || "does not fit"
    raise InvalidArguments.new(name, [JSON::Schema::Error.new("", "", "type", message)])
  end
end

# Holds the tools of an application, as the service `tools`.
#
# Emits `tools/changed` in the background when tools come or go.
class ToolCall::Tools < Cordis::Service
  @tools = {} of String => Tool
  @lock = Mutex.new
  @hooks = Cordis::Waterfall(Call, JSON::Any).new

  def initialize(ctx : Cordis::Context)
    super(ctx, "tools")
  end

  # Adds *tools*, all or none, and returns a proc that removes them.
  #
  # Raises `DuplicateTool` when a name is taken.
  def register(tools : Enumerable(Tool)) : Cordis::Disposable
    tools = tools.to_a
    @lock.synchronize do
      names = Set(String).new
      tools.each do |tool|
        next if !@tools.has_key?(tool.name) && names.add?(tool.name)
        raise DuplicateTool.new("Tool #{tool.name} is already registered")
      end
      tools.each { |tool| @tools[tool.name] = tool }
    end
    changed
    -> { remove(tools) }
  end

  # :ditto:
  def register(*tools : Tool) : Cordis::Disposable
    register(tools.to_a.map(&.as(Tool)))
  end

  # Returns all tools, sorted by name.
  def all : Array(Tool)
    @lock.synchronize { @tools.values }.sort_by!(&.name)
  end

  def tool?(name : String) : Tool?
    @lock.synchronize { @tools[name]? }
  end

  # Runs the block around every call, for approval, logging or policy.
  #
  # The block receives the `Call` and a proc that passes it on. It may pass on other
  # arguments, change the result, raise, or answer without passing the call on. Arguments are
  # validated after all hooks. Returns a proc that removes the hook.
  #
  # ```
  # app.tools.on_call do |call, following|
  #   raise "not allowed" if call.tool.name == "shell.run"
  #   following.call(call)
  # end
  # ```
  def on_call(prepend : Bool = false, &hook : Call, Proc(Call, JSON::Any) -> JSON::Any) : Cordis::Disposable
    @hooks.on(prepend, &hook)
  end

  # Calls the tool *name* and returns its result.
  #
  # *arguments* is anything that serializes to a JSON object. Raises `ToolNotFound`,
  # `InvalidArguments`, or what the tool raises.
  def call(name : String, arguments = NamedTuple.new) : JSON::Any
    tool = tool?(name) || raise ToolNotFound.new("Tool not found: #{name}")
    @hooks.run(Call.new(tool, object(arguments))) do |call|
      errors = call.tool.validate(call.arguments)
      raise InvalidArguments.new(call.tool.name, errors) unless errors.empty?
      call.tool.call(call.arguments)
    end
  end

  # Calls the tool *name* and returns its result as *type*.
  def call(name : String, arguments = NamedTuple.new, *, as type : T.class) : T forall T
    T.from_json(call(name, arguments).to_json)
  end

  private def object(arguments) : Hash(String, JSON::Any)
    return arguments if arguments.is_a?(Hash(String, JSON::Any))
    any = arguments.is_a?(JSON::Any) ? arguments : JSON.parse(arguments.to_json)
    any.as_h? || raise ArgumentError.new("Arguments must be an object")
  end

  # A tool registered later under the same name stays.
  private def remove(tools : Array(Tool)) : Nil
    @lock.synchronize do
      tools.each { |tool| @tools.delete(tool.name) if @tools[tool.name]?.same?(tool) }
    end
    changed
  end

  private def changed : Nil
    ctx.root.events.background("tools/changed")
  rescue Cordis::Errors::Disposed
    # The application is shutting down.
  end
end

Cordis.define_service("tools", ToolCall::Tools)

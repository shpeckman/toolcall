# Offers the tools of a `Source` for as long as the services it needs exist.
#
# With those services present, creating one waits until the tools are loaded; otherwise they
# load in the background later. A failure is logged and leaves the rest of the application
# alone: see `#error`, and try again with `#retry`.
class ToolCall::Extension < Cordis::Service
  @requires : Array(String)

  # The block opens the source. It runs again whenever a needed service comes back.
  #
  # *name* must be unique among services. *requires* names services needed besides `tools`.
  def initialize(ctx : Cordis::Context, name : String, requires : Array(String) = [] of String, &@open : Cordis::Context -> Source)
    @requires = ["tools"] + requires
    super(ctx, name)
    start
  end

  # :nodoc:
  def inject : Array(String)
    @requires
  end

  # Returns whether the tools are available.
  def active? : Bool
    ctx.node.active?
  end

  # Returns why loading failed, or `nil`.
  def error : Exception?
    ctx.node.last_error if ctx.node.failed?
  end

  # Loads the tools again after a failure.
  def retry : Nil
    ctx.node.retry
  end

  # Removes the tools and releases the source for good.
  def dispose : Nil
    ctx.node.dispose
  end

  private def start : Nil
    ctx.node.effect(name) { load }
  rescue ex
    # Already logged; failing in the background would not raise either.
    raise ex unless ctx.node.failed?
  end

  private def load : Cordis::Disposable
    # Kept for the teardown, when the service may be gone from the context.
    registry = ctx.tools
    source = @open.call(ctx)
    begin
      remove = registry.register(source.tools)
    rescue ex
      source.close
      raise ex
    end
    -> do
      remove.call
      source.close
    end
  rescue ex
    Log.error { "Cannot load #{name}: #{ex.message}" }
    raise ex
  end
end

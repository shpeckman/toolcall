# Hands out secrets by name, as the service `credentials`.
#
# Extensions that need one wait until this service exists, and stop when it goes.
#
# ```
# ToolCall::Credentials.new(app) { |name| ENV[name]? }
# ```
class ToolCall::Credentials < Cordis::Service
  # The block returns the secret with the given name, or `nil`. It is asked for every use,
  # so that secrets can be renewed.
  def initialize(ctx : Cordis::Context, &@lookup : String -> String?)
    super(ctx, "credentials")
  end

  # Returns the secret *name*. Raises `ConfigurationError` when there is none.
  def fetch(name : String) : String
    @lookup.call(name).presence || raise ConfigurationError.new("No credential named #{name.inspect}")
  end
end

Cordis.define_service("credentials", ToolCall::Credentials)

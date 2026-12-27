require "./utcp"

# Offers the operations of an OpenAPI specification, named `name.operation`.
#
# ```
# ToolCall::OpenAPI.new(app, "petstore", "https://petstore3.swagger.io/api/v3/openapi.json")
# ```
class ToolCall::OpenAPI < ToolCall::Extension
  # *specification* is a URL or the path of a file.
  #
  # *auth* is sent along with calls to operations that ask for its kind of credentials.
  # *base_url* is needed for files that name no absolute server, and only allowed for files.
  def initialize(ctx : Cordis::Context, name : String, specification : String | Path, *, auth : ::UTCP::Auth? = nil,
                 base_url : String? = nil, root : String | Path = Dir.current)
    remote = specification.is_a?(String) && specification.matches?(/\Ahttps?:/i)
    raise ConfigurationError.new("OpenAPI #{name}: base_url only applies to files") if remote && base_url
    super(ctx, "openapi/#{name}") do |_|
      if remote
        via = ::UTCP::HTTP.new(specification.to_s, auth_tools: auth)
      else
        via = ::UTCP::File.new(specification.to_s, auth_tools: auth, base_url: base_url, allowed_communication_protocols: ["http"])
      end
      UTCP::ManualSource.load_literally(name, via, root).as(Source)
    end
  end
end

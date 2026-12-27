# A call on its way to a tool, as hooks see it.
struct ToolCall::Call
  getter tool : Tool
  getter arguments : Hash(String, JSON::Any)

  def initialize(@tool : Tool, @arguments : Hash(String, JSON::Any))
  end

  # Returns a copy with other arguments, to pass on instead.
  def with(arguments : Hash(String, JSON::Any)) : Call
    Call.new(@tool, arguments)
  end
end

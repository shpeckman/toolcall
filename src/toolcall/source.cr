# Holds the tools of one `Extension`, and what they need open.
abstract class ToolCall::Source
  # Returns the tools to offer. Called once.
  abstract def tools : Array(Tool)

  # Releases connections and processes.
  def close : Nil
  end
end

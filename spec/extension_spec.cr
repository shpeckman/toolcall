require "./spec_helper"

private class FakeSource < ToolCall::Source
  class_getter open = 0

  def initialize(@names : Array(String))
    @@open += 1
  end

  def tools : Array(ToolCall::Tool)
    @names.map { |name| add(name) }
  end

  def close : Nil
    @@open -= 1
  end
end

private def extension(app, name, tools = [name], requires = [] of String)
  ToolCall::Extension.new(app, name, requires) { |_| FakeSource.new(tools).as(ToolCall::Source) }
end

describe ToolCall::Extension do
  it "offers tools until it is disposed" do
    with_app do |app|
      one = extension(app, "one")
      one.active?.should be_true
      app.tools.tool?("one").should_not be_nil
      one.dispose
      app.tools.all.should be_empty
      FakeSource.open.should eq(0)
    end
  end

  it "waits for the services it needs, and stops without them" do
    with_app(tools: false) do |app|
      one = extension(app, "one", requires: ["credentials"])
      tools = ToolCall::Tools.new(app)
      one.active?.should be_false
      credentials = ToolCall::Credentials.new(app) { |_| nil }
      eventually { one.active? }
      tools.all.size.should eq(1)

      credentials.ctx.node.dispose
      eventually { tools.all.empty? }
      eventually { FakeSource.open == 0 }
      ToolCall::Credentials.new(app) { |_| nil }
      eventually { one.active? && tools.all.size == 1 }
    end
    FakeSource.open.should eq(0)
  end

  it "releases the source when the tools service goes first" do
    with_app do |app|
      one = extension(app, "one")
      app.tools.ctx.node.dispose
      eventually { !one.active? && FakeSource.open == 0 }
    end
  end

  {true, false}.each do |early|
    it "contains a failure, #{early ? "tools first" : "tools later"}" do
      with_app(tools: early) do |app|
        two = extension(app, "two", ["same", "extra"])
        other = extension(app, "other")
        remove = nil
        if early
          two.dispose
          remove = app.tools.register(add("same"))
          two = extension(app, "again", ["extra", "same"])
        else
          two.dispose
          two = ToolCall::Extension.new(app, "again") { |_| FakeSource.new(["x", "x"]).as(ToolCall::Source) }
          ToolCall::Tools.new(app)
        end
        eventually { !two.error.nil? }
        eventually { other.active? }
        two.error.should be_a(ToolCall::DuplicateTool)
        app.tools.tool?("extra").should be_nil
        FakeSource.open.should eq(1)
        if remove
          remove.call
          two.retry
          eventually { two.active? }
          two.error.should be_nil
          app.tools.tool?("extra").should_not be_nil
        end
      end
      FakeSource.open.should eq(0)
    end
  end
end

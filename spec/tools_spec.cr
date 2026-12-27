require "./spec_helper"

describe ToolCall::Tools do
  it "calls tools written in Crystal" do
    with_app do |app|
      app.tools.register(add)
      app.tools.call("add", {a: 1, b: 2}).should eq(3)
      app.tools.call("add", {a: 1, b: 2}, as: Int32).should eq(3)
      app.tools.all.map(&.name).should eq(["add"])
      expect_raises(ToolCall::ToolNotFound) { app.tools.call("nope") }
      expect_raises(ToolCall::InvalidArguments, "add") { app.tools.call("add", {a: 1}) }
    end
  end

  it "refuses numbers the type cannot hold" do
    with_app do |app|
      app.tools.register(add)
      {"3000000000", "1.0"}.each do |number|
        expect_raises(ToolCall::InvalidArguments, "add") { app.tools.call("add", JSON.parse(%({"a": #{number}, "b": 1}))) }
      end
    end
  end

  it "takes types that contain themselves" do
    with_app do |app|
      app.tools.register(ToolCall::Tool.define("tree", TreeArgs, &.children.size))
      app.tools.tool?("tree").not_nil!.inputs["type"].should eq("object")
      app.tools.call("tree", JSON.parse(%({"children": [{"children": []}]}))).should eq(1)
      expect_raises(ToolCall::InvalidArguments) { app.tools.call("tree", JSON.parse(%({"children": [{}]}))) }
    end
  end

  it "registers all tools or none" do
    with_app do |app|
      app.tools.register(add)
      expect_raises(ToolCall::DuplicateTool) { app.tools.register(add("other"), add) }
      expect_raises(ToolCall::DuplicateTool) { app.tools.register(add("twice"), add("twice")) }
      app.tools.all.map(&.name).should eq(["add"])
    end
  end

  it "removes only its own tools" do
    with_app do |app|
      remove = app.tools.register(add)
      remove.call
      app.tools.all.should be_empty
      app.tools.register(add)
      remove.call
      app.tools.all.size.should eq(1)
    end
  end

  it "lets hooks refuse, answer and change calls" do
    with_app do |app|
      app.tools.register(add)
      remove = app.tools.on_call do |call, following|
        case call.arguments["a"]?
        when 0 then raise "refused"
        when 1 then JSON::Any.new("answered")
        else        following.call(call.with(call.arguments.merge({"b" => JSON::Any.new(10_i64)})))
        end
      end
      expect_raises(Exception, "refused") { app.tools.call("add", {a: 0, b: 0}) }
      app.tools.call("add", {a: 1, b: 0}).should eq("answered")
      app.tools.call("add", {a: 2, b: 0}).should eq(12)
      remove.call
      app.tools.call("add", {a: 2, b: 0}).should eq(2)
    end
  end

  it "validates what hooks pass on" do
    with_app do |app|
      app.tools.register(add)
      app.tools.on_call { |call, following| following.call(call.with({"a" => JSON::Any.new("x")})) }
      expect_raises(ToolCall::InvalidArguments) { app.tools.call("add", {a: 1, b: 2}) }
    end
  end
end

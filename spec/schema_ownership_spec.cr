require "./spec_helper"

describe Fm::Schema do
  it "preserves titles through arrays, unions and dictionary values without mutating caller input" do
    source = %({"properties":{"my_key":{"items":{"oneOf":[{"additionalProperties":{"properties":{}}},{"const":4}]}},"plain":{"type":"string"}}})
    doc = JSON.parse(source)
    output = Fm::Schema.normalize(doc, "Tool")
    options = output["properties"]["my_key"]["items"]["anyOf"]
    options[0]["additionalProperties"]["title"].should eq("ToolMyKeyItemOption1Value")
    options[1]["enum"][0].should eq(4)
    Fm::Schema.normalize_json(source, "Tool").should eq(output.to_json)
    Fm::Schema.normalize(output, "Tool").should eq(output)
    output["properties"]["plain"].as_h.clear
    doc.to_json.should eq(source)
  end
end

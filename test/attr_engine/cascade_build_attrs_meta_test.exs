defmodule AttrEngine.CascadeBuildAttrsMetaTest do
  use ExUnit.Case, async: true

  alias AttrEngine.Cascade
  alias AttrEngine.Schema.Attribute.{DataConfig, UIConfig}

  defp attr(fields),
    do:
      Map.merge(
        %{handle: "attr", searchable: false, exportable: false, data_config: %{}, ui_config: %{}},
        Map.new(fields)
      )

  defp asa(fields),
    do:
      Map.merge(
        %{
          handle: nil,
          sort: 0,
          searchable: false,
          exportable: false,
          data_config: %{},
          ui_config: %{},
          attribute: attr([])
        },
        Map.new(fields)
      )

  test "plain-map configs reach attrs_meta with every key, including ones no embedded schema declares" do
    row =
      asa(
        handle: "category",
        attribute:
          attr(
            data_config: %{
              "type" => "reference",
              "localized" => true,
              "multi" => true,
              "target_catalog" => "product_categories",
              "options" => ["a", "b"]
            },
            ui_config: %{
              "widget" => "select",
              "label" => "Category",
              "classes" => "w-full",
              "tag" => "span"
            }
          )
      )

    [meta] = Cascade.build_attrs_meta([row])

    assert meta.handle == "category"
    assert meta.type == :reference
    assert meta.localized

    assert meta.data_config == %{
             "type" => "reference",
             "localized" => true,
             "multi" => true,
             "target_catalog" => "product_categories",
             "options" => ["a", "b"]
           }

    assert meta.ui_config == %{
             "widget" => "select",
             "label" => "Category",
             "classes" => "w-full",
             "tag" => "span"
           }
  end

  test "ASA configs deep-merge over the attribute's" do
    row =
      asa(
        handle: "title",
        data_config: %{"localized" => false, "editor_config" => %{"max" => 80}},
        ui_config: %{"classes" => "text-3xl"},
        attribute:
          attr(
            data_config: %{
              "type" => "string",
              "localized" => true,
              "editor_config" => %{"min" => 1}
            },
            ui_config: %{"classes" => "text-base", "tag" => "h2"}
          )
      )

    [meta] = Cascade.build_attrs_meta([row])

    refute meta.localized

    assert meta.data_config == %{
             "type" => "string",
             "localized" => false,
             "editor_config" => %{"min" => 1, "max" => 80}
           }

    assert meta.ui_config == %{"classes" => "text-3xl", "tag" => "h2"}
  end

  test "attribute configs given as embedded structs are normalised as before" do
    row =
      asa(
        handle: "body",
        attribute:
          attr(
            data_config: %DataConfig{type: "string", required: true},
            ui_config: %UIConfig{hidden?: true}
          )
      )

    [meta] = Cascade.build_attrs_meta([row])

    assert meta.type == :string
    assert meta.data_config["required"] == true
    assert meta.ui_config["hidden?"] == true
    refute Map.has_key?(meta.data_config, "id")
  end

  test "keeps the given order, falls back to the attribute's handle, defaults type and sort" do
    rows = [
      asa(handle: "b", sort: 2),
      asa(handle: nil, sort: nil, attribute: attr(handle: "from_attr")),
      asa(handle: "a", sort: 1, searchable: true)
    ]

    assert [
             %{handle: "b", sort: 2},
             %{handle: "from_attr", sort: 0, type: :string},
             %{handle: "a", searchable: true}
           ] =
             Cascade.build_attrs_meta(rows)
  end

  test "a field defined on the ASA alone (no attribute) takes everything from the ASA" do
    row =
      asa(
        handle: "eyebrow",
        sort: 3,
        searchable: true,
        data_config: %{"type" => "string", "localized" => true},
        ui_config: %{"tag" => "p"},
        attribute: nil
      )

    assert [
             %{
               handle: "eyebrow",
               type: :string,
               localized: true,
               data_config: %{"type" => "string", "localized" => true},
               ui_config: %{"tag" => "p"},
               searchable: true,
               exportable: false,
               sort: 3
             }
           ] = Cascade.build_attrs_meta([row])
  end

  test "a type name with no atom stays a string instead of raising" do
    name = "attr_engine_test_type_" <> Integer.to_string(System.unique_integer([:positive]))
    row = asa(handle: "contact_email", attribute: nil, data_config: %{"type" => name})

    assert [%{type: ^name}] = Cascade.build_attrs_meta([row])
  end

  test "an empty list gives an empty list" do
    assert Cascade.build_attrs_meta([]) == []
  end
end

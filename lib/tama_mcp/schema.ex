defmodule TamaMCP.Schema do
  @moduledoc false
  # Internal schema builder and JSON Schema Draft 2020-12 validation.
  #
  # The tool DSL is an ergonomic builder over ordinary JSON Schema maps. This
  # module owns the builder and the jsonschex boundary so tools never touch the
  # validator directly. Schemas are compiled once and reused.

  alias __MODULE__.Walker
  alias TamaMCP.JSON

  @type compiled :: term()

  @dialects [
    "https://json-schema.org/draft/2020-12/schema",
    "https://json-schema.org/draft/2020-12/schema#"
  ]

  defmodule Error do
    @moduledoc false

    defexception [:message]
  end

  @doc """
  Compiles a JSON Schema Draft 2020-12 map for reuse.

  Returns `{:ok, compiled}` or `{:error, reason}` with a bounded reason.
  """
  @spec compile(map()) :: {:ok, compiled()} | {:error, String.t()}
  def compile(schema) when is_map(schema) do
    with :ok <- validate_json(schema),
         :ok <- validate_dialects(schema) do
      compile_validated(schema)
    end
  end

  # jsonschex raises instead of returning an error for some malformed keyword
  # values (for example array-form `items`). Keep the documented
  # `{:error, reason}` contract and never echo the exception, which can embed
  # arbitrary schema values.
  defp compile_validated(schema) do
    case JSONSchex.compile(schema) do
      {:ok, compiled} -> {:ok, compiled}
      {:error, reason} -> {:error, format_compile_error(reason)}
    end
  rescue
    _exception -> {:error, "invalid JSON schema: malformed schema keyword value"}
  end

  defp validate_json(schema) do
    if JSON.value?(schema) do
      :ok
    else
      {:error, "JSON Schema must contain only JSON values and UTF-8 string keys"}
    end
  end

  @doc "Builds a root schema that validates one definition of a schema document."
  @spec definition_root(map(), String.t()) :: map()
  def definition_root(document, definition) do
    %{
      "$schema" => document["$schema"],
      "$defs" => document["$defs"],
      "$ref" => "#/$defs/#{definition}"
    }
  end

  @doc "Validates data against a compiled schema. Returns `:ok` or `{:error, details}`."
  @spec validate(compiled(), term()) :: :ok | {:error, [String.t()]}
  def validate(compiled, data) do
    case JSONSchex.validate(compiled, data) do
      :ok -> :ok
      {:error, errors} -> {:error, Enum.map(errors, &format_validation_error/1)}
    end
  end

  @doc "Formats compile errors as bounded strings."
  @spec format_compile_error(term()) :: String.t()
  def format_compile_error(reason) do
    "invalid JSON schema: " <> bounded(JSONSchex.format_error(reason))
  end

  # Rules whose jsonschex message reads the error path itself.
  @path_message_rules [:invalid_keyword_value, :invalid_regex, :unsupported_vocabulary]

  # jsonschex renders nested paths as iodata, so an array index becomes a raw
  # byte (invalid UTF-8 from 128) and raises from 256. Render those instance
  # locations here and leave every other message to jsonschex unchanged.
  defp format_validation_error(
         %JSONSchex.Types.Error{path: [_, _ | _] = path, rule: rule} = error
       )
       when rule not in @path_message_rules do
    if Enum.any?(path, &is_integer/1) do
      location = path |> Enum.reverse() |> Enum.map_join("/", &to_string/1)
      bounded("At /#{location}: " <> JSONSchex.format_error(%{error | path: []}))
    else
      bounded(JSONSchex.format_error(error))
    end
  end

  defp format_validation_error(error) do
    bounded(JSONSchex.format_error(error))
  end

  defp bounded(string) when is_binary(string) do
    case String.split(string, "\n") do
      [first | _] -> String.trim(first)
      [] -> "unknown schema error"
    end
  end

  @doc """
  Builds an object schema from declared fields.

  `fields` is a list of `{name, type, opts}` tuples in declaration order.
  Options: `:allow_unknown_keys` (default `false`, which emits
  `additionalProperties: false`).
  """
  @spec build_object_schema([{atom(), term(), keyword()}], keyword()) :: map()
  def build_object_schema(fields, opts \\ []) when is_list(fields) do
    allow_unknown? = Keyword.get(opts, :allow_unknown_keys, false)

    properties =
      fields
      |> Enum.map(fn {name, type, field_opts} ->
        {to_string(name), field_schema(type, field_opts)}
      end)
      |> Map.new()

    required =
      fields
      |> Enum.filter(fn {_name, _type, opts} -> Keyword.get(opts, :required, false) end)
      |> Enum.map(&elem(&1, 0))
      |> Enum.map(&to_string/1)

    schema = %{"type" => "object", "properties" => properties}
    schema = if required == [], do: schema, else: Map.put(schema, "required", required)
    Map.put(schema, "additionalProperties", allow_unknown?)
  end

  @doc "Builds the schema map for a single declared field type."
  @spec field_schema(term(), keyword()) :: map()
  def field_schema(type, opts \\ []) do
    schema = type_schema(type)
    apply_common_options(schema, opts, constraint_type(type))
  end

  defp constraint_type({:nullable, type}), do: constraint_type(type)
  defp constraint_type(type), do: type

  @primitive_types [:string, :integer, :number, :boolean]

  @doc "Builds the base schema map for a field type."
  @spec type_schema(term()) :: map()
  def type_schema({:enum, values}), do: enum_schema(values)

  def type_schema({:array, item}),
    do: %{"type" => "array", "items" => type_schema(item)}

  def type_schema({:nullable, item}),
    do: %{"anyOf" => [type_schema(item), %{"type" => "null"}]}

  def type_schema({:object, fields, allow_unknown?})
      when is_list(fields) and is_boolean(allow_unknown?),
      do: build_object_schema(fields, allow_unknown_keys: allow_unknown?)

  def type_schema({:raw, map}) when is_map(map), do: map
  def type_schema(:object), do: %{"type" => "object"}

  def type_schema(primitive) when primitive in @primitive_types,
    do: %{"type" => to_string(primitive)}

  def type_schema(other),
    do: raise(Error, message: "unsupported field type: #{inspect(other)}")

  defp enum_schema(values) when is_list(values) and values != [] do
    kind = enum_kind!(values)
    Map.put(%{"type" => kind}, "enum", Enum.sort_by(values, &to_string/1))
  end

  defp enum_schema(_),
    do: raise(Error, message: "enum values must be a non-empty list")

  defp validate_dialects(schema) do
    with :ok <- validate_dialect(schema) do
      Enum.reduce_while(Walker.children(schema), :ok, &validate_child/2)
    end
  end

  defp validate_child(child, :ok) when is_map(child) do
    case validate_dialects(child) do
      :ok -> {:cont, :ok}
      {:error, _reason} = error -> {:halt, error}
    end
  end

  defp validate_child(_boolean_or_invalid, :ok), do: {:cont, :ok}

  defp validate_dialect(schema) do
    case Map.fetch(schema, "$schema") do
      :error ->
        :ok

      {:ok, dialect} when dialect in @dialects ->
        :ok

      {:ok, dialect} ->
        {:error,
         "unsupported JSON Schema dialect #{inspect(dialect)}; " <>
           "TamaMCP supports Draft 2020-12 only"}
    end
  end

  defp enum_kind!(values) do
    cond do
      Enum.all?(values, &is_binary/1) ->
        "string"

      Enum.all?(values, &is_integer/1) ->
        "integer"

      Enum.all?(values, &is_number/1) ->
        "number"

      true ->
        raise Error,
          message: "enum values must all be strings, integers, or numbers"
    end
  end

  defp apply_common_options(schema, opts, type) do
    schema
    |> maybe_put("title", Keyword.get(opts, :title))
    |> maybe_put("description", Keyword.get(opts, :description))
    |> maybe_put_option("default", opts, :default)
    |> maybe_put(
      "minLength",
      validated_length(Keyword.get(opts, :min_length), type, :min_length)
    )
    |> maybe_put(
      "maxLength",
      validated_length(Keyword.get(opts, :max_length), type, :max_length)
    )
    |> maybe_put("minimum", validated_number_bound(Keyword.get(opts, :min), type))
    |> maybe_put("maximum", validated_number_bound(Keyword.get(opts, :max), type))
    |> maybe_put("pattern", validated_pattern(Keyword.get(opts, :pattern), type))
  end

  defp maybe_put(schema, _key, nil), do: schema
  defp maybe_put(schema, key, value), do: Map.put(schema, key, value)

  defp maybe_put_option(schema, key, opts, option) do
    case Keyword.fetch(opts, option) do
      {:ok, value} -> Map.put(schema, key, value)
      :error -> schema
    end
  end

  defp validated_length(value, :string, _option) when is_integer(value) and value >= 0,
    do: value

  defp validated_length(value, :string, option) when is_integer(value),
    do: raise(Error, message: "#{option} must be a non-negative integer")

  defp validated_length(nil, _type, _option), do: nil

  defp validated_length(_value, type, option),
    do: raise(Error, message: "#{option} applies only to string fields (got #{inspect(type)})")

  defp validated_number_bound(nil, _type), do: nil

  defp validated_number_bound(value, type) when type in [:integer, :number] do
    if(is_number(value), do: value, else: number_bound_error(value, type))
  end

  defp validated_number_bound(_value, type),
    do: raise(Error, message: "min/max apply only to number fields (got #{inspect(type)})")

  defp number_bound_error(value, type),
    do:
      raise(Error,
        message: "min/max must be numeric for #{type} fields (got #{inspect(value)})"
      )

  defp validated_pattern(value, :string) when is_binary(value) and value != "", do: value
  defp validated_pattern(nil, _type), do: nil

  defp validated_pattern(_value, type),
    do: raise(Error, message: "pattern applies only to string fields (got #{inspect(type)})")
end

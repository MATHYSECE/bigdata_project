{#
  BAAC codes are stored as quoted strings, sometimes with a leading space (" -1").
  -1 means "not filled in": it becomes NULL, as well as empty strings and non numeric values.
#}
{% macro clean_int(column) -%}
    nullif(try_cast(trim({{ column }}) as integer), -1)
{%- endmacro %}

{#- Identifiers are written with non-breaking spaces (U+00A0) as thousands separators: "203 988 486" -#}
{% macro clean_id(column) -%}
    replace(replace(trim({{ column }}), chr(160), ''), ' ', '')
{%- endmacro %}

{#
  Keeps the most recent version of each record from an incremental CDC sync.
  Ties on updated_at are broken by the Airbyte extraction time, so re-delivered rows are idempotent.
#}
{% macro latest_record(primary_key) -%}
    qualify row_number() over (
        partition by {{ primary_key }}
        order by updated_at desc, _airbyte_extracted_at desc
    ) = 1
{%- endmacro %}

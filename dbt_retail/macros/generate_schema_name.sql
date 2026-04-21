-- Custom schema naming macro.
-- Default dbt behaviour: DEV_STAGING, DEV_MARTS (prefixes with target name).
-- This macro gives STAGING, MARTS in prod; DEV_STAGING, DEV_MARTS in dev.

{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.schema -%}
    {%- if custom_schema_name is none -%}
        {{ default_schema }}
    {%- elif target.name == 'prod' -%}
        {{ custom_schema_name | trim | upper }}
    {%- else -%}
        {{ default_schema }}_{{ custom_schema_name | trim | upper }}
    {%- endif -%}
{%- endmacro %}

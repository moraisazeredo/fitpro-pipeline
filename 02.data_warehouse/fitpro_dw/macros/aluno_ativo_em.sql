{#
    Conceito central (Etapa 9.1): aluno ativo em uma data D.

    Ativo em D  <=>  data_matricula <= D  e  (data_cancelamento é nula  ou  data_cancelamento >= D)

    - Validação 3: data_cancelamento nula = contrato ativo.
    - O dia do cancelamento conta como último dia de contrato (por isso >=). Assim, quem cancela no
      dia 1 do mês ainda é ativo no dia 1: todo cancelamento do mês sai da base de ativos do dia 1
      (o numerador do churn fica contido no denominador).
    - Deriva tudo das datas, não da coluna status: status é uma foto atual, as datas permitem
      responder "ativo em qualquer dia". Na Etapa 5/8 status e datas não discordam (0 casos).

    Uso: where {{ aluno_ativo_em("'2025-12-31'::date") }}
         where {{ aluno_ativo_em('m.inicio_mes', alias='a') }}
#}
{% macro aluno_ativo_em(data, alias=none) -%}
    {%- set p = alias ~ '.' if alias else '' -%}
    ({{ p }}data_matricula <= {{ data }}
     and ({{ p }}data_cancelamento is null or {{ p }}data_cancelamento >= {{ data }}))
{%- endmacro %}


{#
    Aluno ativo em ALGUM dia do período [inicio, fim] (usado no denominador da frequência).
#}
{% macro aluno_ativo_no_periodo(inicio, fim, alias=none) -%}
    {%- set p = alias ~ '.' if alias else '' -%}
    ({{ p }}data_matricula <= {{ fim }}
     and ({{ p }}data_cancelamento is null or {{ p }}data_cancelamento >= {{ inicio }}))
{%- endmacro %}

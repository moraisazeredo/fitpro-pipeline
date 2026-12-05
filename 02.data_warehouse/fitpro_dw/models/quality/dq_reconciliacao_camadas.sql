-- Reconciliação de contagens entre camadas: nenhuma linha pode se perder no caminho.
-- Grão: 1 linha por tabela.
-- linhas_intermediate fica nula para tabelas que não têm modelo intermediate.
-- Para incluir um novo intermediate, preencha o terceiro item da tupla.

{% set tabelas = [
    ('dim_unidade',     'stg_unidade',    none),
    ('dim_plano',       'stg_plano',      none),
    ('dim_aluno',       'stg_aluno',      none),
    ('dim_calendario',  'stg_calendario', none),
    ('fato_checkins',   'stg_checkins',   'int_checkins'),
    ('fato_pagamentos', 'stg_pagamentos', none),
] %}

with contagens as (
{% for raw, stg, int in tabelas %}
    select
        '{{ raw }}'::text                                       as tabela,
        (select count(*) from {{ source('raw', raw) }})         as linhas_raw,
        (select count(*) from {{ ref(stg) }})                   as linhas_staging,
        {% if int %}
        (select count(*) from {{ ref(int) }})                   as linhas_intermediate
        {% else %}
        null::bigint                                            as linhas_intermediate
        {% endif %}
    {% if not loop.last %}union all{% endif %}
{% endfor %}
)

select
    tabela,
    linhas_raw,
    linhas_staging,
    linhas_intermediate,
    linhas_raw - linhas_staging                                 as diferenca,
    case
        when linhas_raw = linhas_staging
         and coalesce(linhas_intermediate, linhas_staging) = linhas_staging then 'OK'
        else 'DIVERGENTE'
    end                                                         as status
from contagens

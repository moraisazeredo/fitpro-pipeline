-- Reconciliação de contagens entre camadas: nenhuma linha pode se perder na staging.
-- Grão: 1 linha por tabela.
-- Quando a camada intermediate existir, acrescente a coluna linhas_intermediate aqui.

{% set tabelas = [
    ('dim_unidade',     'stg_unidade'),
    ('dim_plano',       'stg_plano'),
    ('dim_aluno',       'stg_aluno'),
    ('dim_calendario',  'stg_calendario'),
    ('fato_checkins',   'stg_checkins'),
    ('fato_pagamentos', 'stg_pagamentos'),
] %}

with contagens as (
{% for raw, stg in tabelas %}
    select
        '{{ raw }}'::text                                       as tabela,
        (select count(*) from {{ source('raw', raw) }})         as linhas_raw,
        (select count(*) from {{ ref(stg) }})                   as linhas_staging
    {% if not loop.last %}union all{% endif %}
{% endfor %}
)

select
    tabela,
    linhas_raw,
    linhas_staging,
    linhas_raw - linhas_staging                                 as diferenca,
    case when linhas_raw = linhas_staging then 'OK' else 'DIVERGENTE' end as status
from contagens

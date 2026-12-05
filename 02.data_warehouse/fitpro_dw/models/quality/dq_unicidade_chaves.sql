-- Validação 4: unicidade das chaves primárias.
-- Grão: 1 linha por tabela × chave. Quantidade zero também aparece (o slide pede "repetidas = 0 ou listadas").

{% set chaves = [
    ('stg_unidade',    'id_unidade'),
    ('stg_plano',      'id_plano'),
    ('stg_aluno',      'id_aluno'),
    ('stg_calendario', 'data'),
    ('stg_checkins',   'id_checkin'),
    ('stg_pagamentos', 'id_pagamento'),
] %}

{% for tabela, chave in chaves %}
select
    '{{ tabela }}'::text                              as tabela,
    '{{ chave }}'::text                               as chave,
    count(*)                                          as qtd_linhas,
    count(distinct {{ chave }})                       as qtd_distintos,
    count(*) - count({{ chave }})                     as qtd_nulos,
    count({{ chave }}) - count(distinct {{ chave }})  as qtd_repetidos
from {{ ref(tabela) }}
{% if not loop.last %}union all{% endif %}
{% endfor %}

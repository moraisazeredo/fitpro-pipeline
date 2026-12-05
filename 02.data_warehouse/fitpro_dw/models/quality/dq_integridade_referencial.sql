-- Validação 5: integridade referencial.
-- Grão: 1 linha por relação fato/dimensão -> dimensão. Quantidade zero também aparece.
-- Órfão = valor preenchido na origem que não existe na tabela de destino.

{% set relacoes = [
    {'origem': 'stg_checkins',   'coluna': 'id_aluno',          'destino': 'stg_aluno',      'campo': 'id_aluno'},
    {'origem': 'stg_checkins',   'coluna': 'id_unidade',        'destino': 'stg_unidade',    'campo': 'id_unidade'},
    {'origem': 'stg_checkins',   'coluna': 'data',              'destino': 'stg_calendario', 'campo': 'data'},
    {'origem': 'stg_pagamentos', 'coluna': 'id_aluno',          'destino': 'stg_aluno',      'campo': 'id_aluno'},
    {'origem': 'stg_aluno',      'coluna': 'id_plano',          'destino': 'stg_plano',      'campo': 'id_plano'},
    {'origem': 'stg_aluno',      'coluna': 'id_unidade_origem', 'destino': 'stg_unidade',    'campo': 'id_unidade'},
] %}

{% for r in relacoes %}
select
    '{{ r.origem }}.{{ r.coluna }} -> {{ r.destino }}.{{ r.campo }}'::text  as relacao,
    '{{ r.origem }}'::text                                                  as tabela_origem,
    '{{ r.coluna }}'::text                                                  as coluna,
    '{{ r.destino }}'::text                                                 as tabela_destino,
    count(*)                                                                as qtd_linhas,
    count(*) filter (where o.{{ r.coluna }} is null)                        as qtd_nulos,
    count(*) filter (where o.{{ r.coluna }} is not null and d.chave is null) as qtd_orfaos
from {{ ref(r.origem) }} o
left join (
    select distinct {{ r.campo }} as chave
    from {{ ref(r.destino) }}
) d
    on d.chave = o.{{ r.coluna }}
{% if not loop.last %}union all{% endif %}
{% endfor %}

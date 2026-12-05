-- Validação 4 (detalhe): lista cada valor de chave que aparece mais de uma vez.
-- Grão: 1 linha por tabela × valor de chave repetido. Vazio = nenhuma chave repetida.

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
    '{{ tabela }}'::text      as tabela,
    '{{ chave }}'::text       as chave,
    {{ chave }}::text         as valor_chave,
    count(*)                  as qtd_ocorrencias
from {{ ref(tabela) }}
where {{ chave }} is not null
group by {{ chave }}
having count(*) > 1
{% if not loop.last %}union all{% endif %}
{% endfor %}

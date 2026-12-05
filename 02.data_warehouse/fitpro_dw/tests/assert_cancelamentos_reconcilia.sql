-- R6: a soma de cancelamentos no ano (cons_retencao_mensal) precisa ser igual aos cancelamentos
-- de 2025 contados direto na staging. Zero linhas = passou.

with consumo as (
    select sum(cancelamentos) as qtd from {{ ref('cons_retencao_mensal') }}
),

staging as (
    select count(*) as qtd
    from {{ ref('stg_aluno') }}
    where data_cancelamento between date '2025-01-01' and date '2025-12-31'
)

select c.qtd as consumo, s.qtd as staging
from consumo c
cross join staging s
where c.qtd <> s.qtd

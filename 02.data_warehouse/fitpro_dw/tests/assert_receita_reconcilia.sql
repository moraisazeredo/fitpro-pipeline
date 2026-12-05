-- R3: a receita da camada de consumo precisa bater com a staging filtrada.
-- soma(cons_receita_mensal.receita_recebida) = soma(stg_pagamentos.valor) com status Pago ou Pago em atraso.
-- O mesmo para o valor em aberto e a quantidade de mensalidades emitidas.
-- Retorna uma linha por métrica que não bate. Zero linhas = passou.

with consumo as (
    select
        sum(receita_recebida)  as receita,
        sum(valor_em_aberto)   as em_aberto,
        sum(qtd_mensalidades)  as emitidas
    from {{ ref('cons_receita_mensal') }}
),

staging as (
    select
        sum(valor) filter (where status_pagamento in ('Pago', 'Pago em atraso')) as receita,
        sum(valor) filter (where status_pagamento = 'Em aberto')                 as em_aberto,
        count(*)   filter (where status_pagamento <> 'Estornado')                as emitidas
    from {{ ref('stg_pagamentos') }}
),

comparacao as (
    select 'receita_recebida' as metrica, c.receita::numeric as consumo, s.receita::numeric as staging
    from consumo c cross join staging s
    union all
    select 'valor_em_aberto', c.em_aberto, s.em_aberto from consumo c cross join staging s
    union all
    select 'qtd_mensalidades', c.emitidas, s.emitidas from consumo c cross join staging s
)

select *
from comparacao
where consumo is distinct from staging
